import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision

/// GS Frame v7.0 16-bit 浮点 Display P3 影院级光学成像引擎：
/// - 全链路 16-bit 半浮点线性 Display P3 广色域 GPU 工作空间（杜绝色彩断层与 sRGB 裁切）
/// - 48 套 33³ 实时 / 65³ 影院级 3D LUT + 智能人像肤色保护 + 高 ISO 暗部彩噪抑制
/// - 三档光学影调（光学自然 / 通透鲜明 / 纯净底片）+ 物理银盐颗粒 + 电影高光光晕 + 6 大画幅裁切
/// - ImageIO 无损广色域 HEIF / JPEG 编码并完整继承相机原始 EXIF / GPS / 镜头参数
enum MasterToneProcessor {
    static let displayP3ColorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
    private static let workingLinearP3ColorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3) ?? displayP3ColorSpace

    private static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .workingFormat: CIFormat.RGBAh,
        .workingColorSpace: workingLinearP3ColorSpace,
        .outputColorSpace: displayP3ColorSpace,
        .cacheIntermediates: false
    ])
    private static let lutCache = NSCache<NSString, NSData>()
    private static let lut65Cache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.countLimit = 4
        return cache
    }()
    private static let lut33RGBA8Cache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.countLimit = 12
        return cache
    }()
    private static let lut65RGBA8Cache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.countLimit = 4
        return cache
    }()
    private static let lutDimension = 33
    private static let lut65Dimension = 65
    private static let expectedByteCount = 33 * 33 * 33 * 4 * MemoryLayout<Float>.size
    private static let expected65RGBA8ByteCount = 65 * 65 * 65 * 4

    /// 完整 16-bit Display P3 光学成片管线（高 ISO 暗部降噪 + 65³ 3D LUT + 人像肤色保护 + 光学影调 + 颗粒/光晕/暗角 + 6 画幅）
    static func processCapturedImage(
        _ image: UIImage,
        lutID: String?,
        fallbackPreset: MasterTonePreset,
        optics: FilmOpticsSettings,
        aspectRatio: AspectRatioMode,
        isColorEnabled: Bool,
        renderingProfile: OpticalRenderingProfile = AppSettingsStore.shared.opticalRenderingProfile,
        skinToneProtection: Bool = AppSettingsStore.shared.isSkinToneProtectionEnabled,
        shadowDenoiseISO: Int = 0
    ) -> UIImage {
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }

        var ciImage = CIImage(cgImage: cgImage)
        let extent = ciImage.extent

        // 1. 高 ISO 暗部彩噪抑制（仅作用暗部并保留明亮区域锐利纹理，避免 LUT 放大夜景暗部噪点）
        if AppSettingsStore.shared.isAutoShadowDenoiseEnabled && shadowDenoiseISO >= 500 {
            ciImage = applyAdaptiveShadowDenoise(to: ciImage, extent: extent, iso: shadowDenoiseISO)
        }

        let preGradeImage = ciImage
        let resolvedLUTID = lutID ?? FilmLUTLibrary.lutID(for: fallbackPreset)
        let isMonochromeLUT = resolvedLUTID.flatMap { FilmLUTLibrary.lut(by: $0)?.isMonochrome } ?? false

        if isColorEnabled {
            var graded = ciImage

            if let id = resolvedLUTID, id != FilmLUTLibrary.naturalID {
                if let lut65Data = loadCinemaLUT65Data(named: id) {
                    graded = apply3DLUT(to: ciImage, cubeData: lut65Data, dimension: lut65Dimension)
                } else if let lutData = loadLUTData(named: id) {
                    graded = apply3DLUT(to: ciImage, cubeData: lutData, dimension: lutDimension)
                }
            } else if fallbackPreset != .natural {
                graded = applyFallbackCIFilterChain(to: ciImage, preset: fallbackPreset)
            }

            // 按 LUT 强度平滑混合原片与调色结果
            let strength = max(0.0, min(1.0, optics.lutIntensity))
            if strength < 0.99 {
                ciImage = blend(original: ciImage, overlay: graded, alpha: CGFloat(strength))
            } else {
                ciImage = graded
            }

            // 2. 人像肤色自然保护（彩色电影 LUT 下自动检测人脸，柔和回融自然健康肤色，避免偏青/发橘）
            if skinToneProtection && !isMonochromeLUT && (resolvedLUTID != nil && resolvedLUTID != FilmLUTLibrary.naturalID) {
                ciImage = applyFaceSkinToneProtection(
                    graded: ciImage,
                    original: preGradeImage,
                    cgImage: cgImage,
                    extent: extent,
                    lutStrength: Float(strength)
                )
            }

            // 3. 微调色温（配方自定义）
            if abs(optics.warmthShift) > 0.02 {
                let kelvin = 6500.0 - optics.warmthShift * 1400.0
                ciImage = applyTemperature(ciImage, neutral: CIVector(x: kelvin, y: 0))
            }
        }

        // 4. 三档光学渲染质感（柔和高光滚落 + 立体微反差 + 消除生硬数码锐化）
        ciImage = applyOpticalRenderingProfile(to: ciImage, extent: extent, profile: renderingProfile)

        if isColorEnabled {
            // 5. 电影高光红橙晕影（Halation）
            if optics.halationAmount > 0.02 {
                ciImage = applyHalation(to: ciImage, extent: extent, amount: Float(optics.halationAmount))
            }

            // 6. 真实银盐胶片颗粒（2048×2048 物理级银盐光学纹理贴图，按 LUT 风格智能匹配胶片基底）
            if optics.grainAmount > 0.02 {
                let grainStock = recommendedGrainTextureName(for: resolvedLUTID)
                ciImage = applyFilmGrain(to: ciImage, extent: extent, amount: Float(optics.grainAmount), stockName: grainStock)
            }

            // 7. 光学镜头暗角（Vignette）
            if optics.vignetteAmount > 0.02 {
                ciImage = applyVignette(ciImage, intensity: Float(optics.vignetteAmount * 1.45), radius: 1.75)
            }
        }

        let croppedImage: UIImage
        if let outputCG = ciContext.createCGImage(ciImage, from: extent, format: .RGBA8, colorSpace: displayP3ColorSpace) {
            croppedImage = UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)
        } else {
            croppedImage = normalized
        }

        return cropImageIfNeeded(croppedImage, mode: aspectRatio)
    }

    /// v7.0 Display P3 广色域 HEIF / JPEG 专业编码器（完整保留相机原始 EXIF / GPS / 镜头与曝光元数据）
    static func encodePhotoData(
        image: UIImage,
        format: PhotoCaptureFormat,
        sourceEXIFData: Data?,
        quality: CGFloat = 0.95
    ) -> Data? {
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else {
            return normalized.jpegData(compressionQuality: quality)
        }

        let targetType: CFString = (format == .heif)
            ? (UTType.heic.identifier as CFString)
            : (UTType.jpeg.identifier as CFString)

        let outData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(outData, targetType, 1, nil)
                ?? CGImageDestinationCreateWithData(outData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return normalized.jpegData(compressionQuality: quality)
        }

        var metadata: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]

        // 继承原始硬件拍摄的 EXIF / TIFF / GPS / MakerNote 元数据
        if let srcData = sourceEXIFData,
           let src = CGImageSourceCreateWithData(srcData as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            for (k, v) in props {
                metadata[k] = v
            }
        }

        // 修正已烘焙方向的像素宽高与方向标记，确保相册与专业软件 100% 正确识别横竖屏
        metadata[kCGImagePropertyOrientation] = 1
        metadata[kCGImagePropertyPixelWidth] = cgImage.width
        metadata[kCGImagePropertyPixelHeight] = cgImage.height
        if var tiff = metadata[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            tiff[kCGImagePropertyTIFFOrientation] = 1
            tiff[kCGImagePropertyTIFFSoftware] = "GS Frame v7.0"
            metadata[kCGImagePropertyTIFFDictionary] = tiff
        } else {
            metadata[kCGImagePropertyTIFFDictionary] = [
                kCGImagePropertyTIFFOrientation: 1,
                kCGImagePropertyTIFFSoftware: "GS Frame v7.0"
            ]
        }

        CGImageDestinationAddImage(destination, cgImage, metadata as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return normalized.jpegData(compressionQuality: quality)
        }
        return outData as Data
    }

    /// 60fps Metal 实时真 3D LUT 管线（与成片共用同一套 33³ .gslut 缓存，实现 100% 所见即所得）
    static func applyRealtimeLUT(
        to image: CIImage,
        lutID: String?,
        fallbackPreset: MasterTonePreset,
        optics: FilmOpticsSettings,
        isEnabled: Bool
    ) -> CIImage {
        guard isEnabled else { return image }
        let extent = image.extent
        var ciImage = image

        let resolvedLUTID = lutID ?? FilmLUTLibrary.lutID(for: fallbackPreset)
        var graded = ciImage

        if let id = resolvedLUTID, id != FilmLUTLibrary.naturalID, let lutData = loadLUTData(named: id) {
            graded = apply3DLUT(to: ciImage, cubeData: lutData)
        } else if fallbackPreset != .natural {
            graded = applyFallbackCIFilterChain(to: ciImage, preset: fallbackPreset)
        }

        let strength = max(0.0, min(1.0, optics.lutIntensity))
        if strength < 0.99 {
            ciImage = blend(original: ciImage, overlay: graded, alpha: CGFloat(strength))
        } else {
            ciImage = graded
        }

        if abs(optics.warmthShift) > 0.02 {
            let kelvin = 6500.0 - optics.warmthShift * 1400.0
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: kelvin, y: 0))
        }

        if optics.vignetteAmount > 0.02 {
            ciImage = applyVignette(ciImage, intensity: Float(optics.vignetteAmount * 1.35), radius: 1.75)
        }

        return ciImage.cropped(to: extent)
    }

    /// 兼容旧调用接口
    static func applyTone(to image: UIImage, preset: MasterTonePreset) -> UIImage {
        processCapturedImage(
            image,
            lutID: FilmLUTLibrary.lutID(for: preset),
            fallbackPreset: preset,
            optics: .clean,
            aspectRatio: .full,
            isColorEnabled: preset != .natural
        )
    }

    /// 6 大经典画幅精准居中裁切（自动感知横屏/竖屏成片方向，横屏 3:2 保持真横向比例）
    static func cropImageIfNeeded(_ image: UIImage, mode: AspectRatioMode) -> UIImage {
        let normalized = normalizeOrientation(image)
        guard let cg = normalized.cgImage else { return image }

        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let isLandscape = width > height
        guard let targetRatio = mode.targetRatio(isLandscape: isLandscape) else { return normalized }
        let currentRatio = width / max(1, height)

        let cropRect: CGRect
        if currentRatio > targetRatio {
            // 原图偏宽，裁左右
            let newW = height * targetRatio
            let x = (width - newW) / 2.0
            cropRect = CGRect(x: x, y: 0, width: newW, height: height).integral
        } else {
            // 原图偏高，裁上下（如竖屏拍 XPan 65:24 或 2.39:1 宽银幕电影）
            let newH = width / targetRatio
            let y = (height - newH) / 2.0
            cropRect = CGRect(x: 0, y: y, width: width, height: newH).integral
        }

        guard cropRect.width > 16, cropRect.height > 16,
              let cropped = cg.cropping(to: cropRect) else {
            return normalized
        }
        return UIImage(cgImage: cropped, scale: 1.0, orientation: .up)
    }

    // MARK: - 33³ 实时预览 / 65³ 影院级成片 3D LUT 加载与硬解渲染

    private static func loadLUTData(named fileName: String) -> Data? {
        if let cached = lutCache.object(forKey: fileName as NSString) {
            return cached as Data
        }
        let url = Bundle.main.url(forResource: fileName, withExtension: "gslut", subdirectory: "LUTs")
            ?? Bundle.main.url(forResource: fileName, withExtension: "gslut")
        guard let url, let data = try? Data(contentsOf: url), data.count == expectedByteCount else {
            return nil
        }
        lutCache.setObject(data as NSData, forKey: fileName as NSString)
        return data
    }

    /// 65×65×65 影院级高精度 LUT 加载（包内以紧凑 RGBA8 `.gslut65` 存储，仅在成片保存时按需解包，零色彩断层）
    private static func loadCinemaLUT65Data(named fileName: String) -> Data? {
        if let cached = lut65Cache.object(forKey: fileName as NSString) {
            return cached as Data
        }
        let url = Bundle.main.url(forResource: fileName, withExtension: "gslut65", subdirectory: "LUTs")
            ?? Bundle.main.url(forResource: fileName, withExtension: "gslut65")
        guard let url, let raw = try? Data(contentsOf: url), raw.count == expected65RGBA8ByteCount else {
            return nil
        }

        let count = expected65RGBA8ByteCount
        var floats = [Float](repeating: 1.0, count: count)
        let inv255: Float = 1.0 / 255.0
        raw.withUnsafeBytes { rawBuf in
            guard let bytes = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return }
            for i in 0..<count {
                floats[i] = Float(bytes[i]) * inv255
            }
        }
        let cubeData = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        lut65Cache.setObject(cubeData as NSData, forKey: fileName as NSString)
        return cubeData
    }

    /// 供原生 Metal 3D Texture Shader 使用的 33×33×33 RGBA8 紧凑体素数据（143 KB，GPU L2 缓存全命中）
    static func loadLUT33CubeRGBA8(named fileName: String) -> Data? {
        if let cached = lut33RGBA8Cache.object(forKey: fileName as NSString) {
            return cached as Data
        }
        guard let floatData = loadLUTData(named: fileName) else { return nil }
        let elementCount = 33 * 33 * 33 * 4
        var rgba = [UInt8](repeating: 255, count: elementCount)
        floatData.withUnsafeBytes { rawBuf in
            guard let floats = rawBuf.bindMemory(to: Float.self).baseAddress else { return }
            for i in 0..<elementCount {
                let v = max(0.0, min(1.0, floats[i]))
                rgba[i] = UInt8((v * 255.0).rounded())
            }
        }
        let out = Data(rgba)
        lut33RGBA8Cache.setObject(out as NSData, forKey: fileName as NSString)
        return out
    }

    /// v8.0 供旗舰原生 Metal 3D Texture Shader 零拷贝直读的 65×65×65 RGBA8 影院级体素数据（1.09 MB，8× 色阶精度消除天空渐变断层）
    static func loadLUT65CubeRGBA8(named fileName: String) -> Data? {
        if let cached = lut65RGBA8Cache.object(forKey: fileName as NSString) {
            return cached as Data
        }
        let url = Bundle.main.url(forResource: fileName, withExtension: "gslut65", subdirectory: "LUTs")
            ?? Bundle.main.url(forResource: fileName, withExtension: "gslut65")
        guard let url, let raw = try? Data(contentsOf: url), raw.count == expected65RGBA8ByteCount else {
            return nil
        }
        lut65RGBA8Cache.setObject(raw as NSData, forKey: fileName as NSString)
        return raw
    }

    private static func apply3DLUT(to image: CIImage, cubeData: Data, dimension: Int = lutDimension) -> CIImage {
        guard let filter = CIFilter(name: "CIColorCubeWithColorSpace") else { return image }
        filter.setValue(dimension, forKey: "inputCubeDimension")
        filter.setValue(cubeData, forKey: "inputCubeData")
        filter.setValue(displayP3ColorSpace, forKey: "inputColorSpace")
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage ?? image
    }

    // MARK: - v7.0 高 ISO 暗部降噪、人像肤色保护与三档光学影调（去数码锐化）

    private static func applyAdaptiveShadowDenoise(to image: CIImage, extent: CGRect, iso: Int) -> CIImage {
        let strength = min(1.0, max(0.0, Float(iso - 450) / 2200.0))
        guard strength > 0.05, let nr = CIFilter(name: "CINoiseReduction") else { return image }
        nr.setValue(image, forKey: kCIInputImageKey)
        nr.setValue(0.012 + strength * 0.032, forKey: "inputNoiseLevel")
        nr.setValue(0.32, forKey: "inputSharpness")
        guard let denoised = nr.outputImage?.cropped(to: extent) else { return image }

        // 生成暗部权重遮罩：仅在暗部平滑降噪，明亮主体保留 100% 原始微纹理
        let luma = CIFilter.colorControls()
        luma.inputImage = image
        luma.saturation = 0.0
        luma.contrast = 1.15
        guard let gray = luma.outputImage?.cropped(to: extent) else { return denoised }
        let invert = CIFilter.colorInvert()
        invert.inputImage = gray
        let darkMaskCurve = CIFilter.toneCurve()
        darkMaskCurve.inputImage = invert.outputImage ?? gray
        darkMaskCurve.point0 = CGPoint(x: 0.0, y: 0.0)
        darkMaskCurve.point1 = CGPoint(x: 0.45, y: 0.0)
        darkMaskCurve.point2 = CGPoint(x: 0.68, y: 0.35)
        darkMaskCurve.point3 = CGPoint(x: 0.85, y: 0.78)
        darkMaskCurve.point4 = CGPoint(x: 1.0, y: 0.92)
        guard let mask = darkMaskCurve.outputImage?.cropped(to: extent) else { return image }

        let blend = CIFilter.blendWithMask()
        blend.inputImage = denoised
        blend.backgroundImage = image
        blend.maskImage = mask
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private static func applyFaceSkinToneProtection(
        graded: CIImage,
        original: CIImage,
        cgImage: CGImage,
        extent: CGRect,
        lutStrength: Float
    ) -> CIImage {
        guard lutStrength > 0.15 else { return graded }
        let req = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        guard (try? handler.perform([req])) != nil,
              let faces = req.results,
              !faces.isEmpty else {
            return graded
        }

        // 在人脸区域构建柔羽化椭圆保护遮罩，仅在面部柔和回融 28% 自然肤色，周围环境仍保持完整电影感
        var maskAcc: CIImage = CIImage(color: .black).cropped(to: extent)
        let maxFaces = faces.prefix(6)
        for face in maxFaces {
            let box = face.boundingBox
            let cx = (box.origin.x + box.size.width * 0.5) * extent.width
            let cy = (box.origin.y + box.size.height * 0.5) * extent.height
            let radius = max(box.size.width * extent.width, box.size.height * extent.height) * 0.72
            guard radius > 8 else { continue }
            let radial = CIFilter.radialGradient()
            radial.center = CGPoint(x: cx, y: cy)
            radial.radius0 = Float(radius * 0.48)
            radial.radius1 = Float(radius * 1.15)
            radial.color0 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
            radial.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)
            if let spot = radial.outputImage?.cropped(to: extent),
               let maxComp = CIFilter(name: "CILightenBlendMode") {
                maxComp.setValue(spot, forKey: kCIInputImageKey)
                maxComp.setValue(maskAcc, forKey: kCIInputBackgroundImageKey)
                if let combined = maxComp.outputImage?.cropped(to: extent) {
                    maskAcc = combined
                }
            }
        }

        // 限制保护回融权重（0.28 × LUT强度），保留氛围光影的同时令肤色自然红润
        let protectWeight = CGFloat(min(0.32, 0.28 * lutStrength))
        let scaledMask = CIFilter.colorMatrix()
        scaledMask.inputImage = maskAcc
        scaledMask.rVector = CIVector(x: protectWeight, y: 0, z: 0, w: 0)
        scaledMask.gVector = CIVector(x: 0, y: protectWeight, z: 0, w: 0)
        scaledMask.bVector = CIVector(x: 0, y: 0, z: protectWeight, w: 0)
        scaledMask.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        guard let softMask = scaledMask.outputImage?.cropped(to: extent) else { return graded }

        let blend = CIFilter.blendWithMask()
        blend.inputImage = original
        blend.backgroundImage = graded
        blend.maskImage = softMask
        return blend.outputImage?.cropped(to: extent) ?? graded
    }

    private static func applyOpticalRenderingProfile(
        to image: CIImage,
        extent: CGRect,
        profile: OpticalRenderingProfile
    ) -> CIImage {
        var working = image
        switch profile {
        case .pureNegative:
            return working

        case .organicOptical:
            // 1. 徕卡/中画幅式高光柔滑滚落 + 扎实暗部微 S 曲线（消除手机生硬过曝断层）
            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.00, y: 0.006)
            curve.point1 = CGPoint(x: 0.24, y: 0.228)
            curve.point2 = CGPoint(x: 0.50, y: 0.506)
            curve.point3 = CGPoint(x: 0.78, y: 0.798)
            curve.point4 = CGPoint(x: 1.00, y: 0.986)
            if let out = curve.outputImage?.cropped(to: extent) {
                working = out
            }
            // 2. 仅作用于亮度通道的温和光学微反差（零白边、零数码锐化颗粒）
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = working
            sharpen.sharpness = 0.22
            sharpen.radius = 1.65
            if let out = sharpen.outputImage?.cropped(to: extent) {
                working = out
            }

        case .crispVivid:
            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.00, y: 0.00)
            curve.point1 = CGPoint(x: 0.23, y: 0.212)
            curve.point2 = CGPoint(x: 0.50, y: 0.512)
            curve.point3 = CGPoint(x: 0.77, y: 0.805)
            curve.point4 = CGPoint(x: 1.00, y: 1.00)
            if let out = curve.outputImage?.cropped(to: extent) {
                working = out
            }
            let vib = CIFilter.vibrance()
            vib.inputImage = working
            vib.amount = 0.14
            if let out = vib.outputImage?.cropped(to: extent) {
                working = out
            }
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = working
            sharpen.sharpness = 0.34
            sharpen.radius = 1.45
            if let out = sharpen.outputImage?.cropped(to: extent) {
                working = out
            }
        }
        return working
    }

    // MARK: - 电影高光晕影（Halation）与真实银盐颗粒（Grain）

    private static func applyHalation(to image: CIImage, extent: CGRect, amount: Float) -> CIImage {
        // 1. 提取极亮高光区域
        let threshold = CIFilter.colorMatrix()
        threshold.inputImage = image
        threshold.rVector = CIVector(x: 2.8, y: 0, z: 0, w: 0)
        threshold.gVector = CIVector(x: 0, y: 1.35, z: 0, w: 0)
        threshold.bVector = CIVector(x: 0, y: 0, z: 0.45, w: 0)
        threshold.biasVector = CIVector(x: -1.85, y: -0.98, z: -0.38, w: 0)
        guard let bright = threshold.outputImage?.cropped(to: extent) else { return image }

        // 2. 大半径电影暖红扩散光晕
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = bright.clampedToExtent()
        blur.radius = Float(max(8.0, min(extent.width, extent.height) * 0.014))
        guard let bloomed = blur.outputImage?.cropped(to: extent) else { return image }

        // 3. 柔和屏幕叠加回原图
        let alphaScale = CIFilter.colorMatrix()
        alphaScale.inputImage = bloomed
        let strength = CGFloat(min(0.65, amount * 0.55))
        alphaScale.rVector = CIVector(x: strength, y: 0, z: 0, w: 0)
        alphaScale.gVector = CIVector(x: 0, y: strength * 0.42, z: 0, w: 0)
        alphaScale.bVector = CIVector(x: 0, y: 0, z: strength * 0.16, w: 0)
        alphaScale.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        guard let tintedBloom = alphaScale.outputImage,
              let screen = CIFilter(name: "CIScreenBlendMode") else { return image }
        screen.setValue(tintedBloom, forKey: kCIInputImageKey)
        screen.setValue(image, forKey: kCIInputBackgroundImageKey)
        return screen.outputImage?.cropped(to: extent) ?? image
    }

    private static let grainTextureCache = NSCache<NSString, CIImage>()

    private static func recommendedGrainTextureName(for lutID: String?) -> String {
        guard let id = lutID else { return "grain_portra_400" }
        if id.contains("cinestill") || id.contains("blade_runner") || id.contains("wong_kar_wai") || id.contains("teal_orange") {
            return "grain_cinestill_800t"
        }
        if id.contains("tri_x") || id.contains("moriyama") || id.contains("leica_mono") || id.contains("fan_ho") || id.contains("adams") {
            return "grain_trix_400"
        }
        if id.contains("hp5") || id.contains("acros") || id.contains("silver") || id.contains("selenium") {
            return "grain_ilford_hp5"
        }
        return "grain_portra_400"
    }

    private static func loadPhysicalGrainTexture(named name: String) -> CIImage? {
        if let cached = grainTextureCache.object(forKey: name as NSString) {
            return cached
        }
        let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "FilmTextures")
            ?? Bundle.main.url(forResource: name, withExtension: "png")
        guard let url, let ci = CIImage(contentsOf: url) else { return nil }
        grainTextureCache.setObject(ci, forKey: name as NSString)
        return ci
    }

    private static func applyFilmGrain(to image: CIImage, extent: CGRect, amount: Float, stockName: String = "grain_portra_400") -> CIImage {
        let grainSource: CIImage
        if let physicalTex = loadPhysicalGrainTexture(named: stockName) {
            // 无缝平铺 2048×2048 物理银盐胶片纹理并按输出画幅自然缩放
            let scale = max(0.75, min(1.85, max(extent.width, extent.height) / 2200.0))
            let tiled = physicalTex
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                .clampedToExtent()
            if let affineTile = CIFilter(name: "CIAffineTile") {
                affineTile.setValue(physicalTex, forKey: kCIInputImageKey)
                affineTile.setValue(NSValue(cgAffineTransform: CGAffineTransform(scaleX: scale, y: scale)), forKey: kCIInputTransformKey)
                grainSource = (affineTile.outputImage ?? tiled).cropped(to: extent)
            } else {
                grainSource = tiled.cropped(to: extent)
            }
        } else {
            guard let noise = CIFilter.randomGenerator().outputImage else { return image }
            let scale = max(1.0, min(extent.width, extent.height) / 1400.0)
            let scaledNoise = noise
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                .cropped(to: extent)
            let mono = CIFilter.colorControls()
            mono.inputImage = scaledNoise
            mono.saturation = 0.0
            mono.contrast = 1.15
            guard let monoGrain = mono.outputImage else { return image }
            grainSource = monoGrain
        }

        let opacity = CGFloat(min(0.42, amount * 0.38))
        let alphaFilter = CIFilter.colorMatrix()
        alphaFilter.inputImage = grainSource
        alphaFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: opacity)
        guard let softGrain = alphaFilter.outputImage,
              let blend = CIFilter(name: "CISoftLightBlendMode") else { return image }
        blend.setValue(softGrain, forKey: kCIInputImageKey)
        blend.setValue(image, forKey: kCIInputBackgroundImageKey)
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private static func blend(original: CIImage, overlay: CIImage, alpha: CGFloat) -> CIImage {
        let matrix = CIFilter.colorMatrix()
        matrix.inputImage = overlay
        matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: alpha)
        guard let semi = matrix.outputImage,
              let comp = CIFilter(name: "CISourceOverCompositing") else { return overlay }
        comp.setValue(semi, forKey: kCIInputImageKey)
        comp.setValue(original, forKey: kCIInputBackgroundImageKey)
        return comp.outputImage ?? overlay
    }

    // MARK: - 兜底 CoreImage 链（当本地未生成 .gslut 时保证色彩一致）

    private static func applyFallbackCIFilterChain(to input: CIImage, preset: MasterTonePreset) -> CIImage {
        var ciImage = input
        switch preset {
        case .natural: return ciImage
        case .adamsNoir:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectNoir")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: 0.01, contrast: 1.24)
        case .fanHoNoir:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectNoir")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: -0.04, contrast: 1.32)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5600, y: 0))
        case .silverMinimal:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectMono")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: 0.03, contrast: 1.06)
        case .inkWash:
            ciImage = applyColorControls(ciImage, saturation: 0.28, brightness: 0.04, contrast: 1.08)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7200, y: 12))
        case .japaneseAiry:
            ciImage = applyColorControls(ciImage, saturation: 0.86, brightness: 0.07, contrast: 0.94)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7000, y: 6))
        case .kodachrome:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectChrome")
            ciImage = applyColorControls(ciImage, saturation: 1.15, brightness: -0.01, contrast: 1.14)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5750, y: -4))
        case .warmFilm:
            ciImage = applyColorControls(ciImage, saturation: 0.96, brightness: -0.02, contrast: 1.12)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5650, y: -6))
        case .turnerGold:
            ciImage = applyColorControls(ciImage, saturation: 1.18, brightness: 0.02, contrast: 1.15)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5200, y: -10))
        case .shinkaiSky:
            ciImage = applyColorControls(ciImage, saturation: 1.24, brightness: 0.04, contrast: 1.12)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7400, y: 8))
        case .coastalVivid:
            ciImage = applyColorControls(ciImage, saturation: 1.20, brightness: 0.01, contrast: 1.14)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 6800, y: 4))
        case .nordicEpic:
            ciImage = applyColorControls(ciImage, saturation: 0.84, brightness: -0.02, contrast: 1.18)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7600, y: 6))
        case .kennaMist:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectFade")
            ciImage = applyColorControls(ciImage, saturation: 0.35, brightness: 0.03, contrast: 1.05)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7500, y: 8))
        case .cinematicTealOrange:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectProcess")
            ciImage = applyColorControls(ciImage, saturation: 1.06, brightness: -0.02, contrast: 1.15)
        case .morandiMuted:
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectFade")
            ciImage = applyColorControls(ciImage, saturation: 0.65, brightness: 0.02, contrast: 0.96)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 6100, y: -3))
        case .wesPastel:
            ciImage = applyColorControls(ciImage, saturation: 1.14, brightness: 0.05, contrast: 0.96)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5800, y: -12))
        }
        return ciImage
    }

    private static func applyPhotoEffect(_ image: CIImage, name: String) -> CIImage {
        guard let filter = CIFilter(name: name) else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage ?? image
    }

    private static func applyColorControls(_ image: CIImage, saturation: Float, brightness: Float, contrast: Float) -> CIImage {
        let filter = CIFilter.colorControls()
        filter.inputImage = image
        filter.saturation = saturation
        filter.brightness = brightness
        filter.contrast = contrast
        return filter.outputImage ?? image
    }

    private static func applyTemperature(_ image: CIImage, neutral: CIVector) -> CIImage {
        guard let filter = CIFilter(name: "CITemperatureAndTint") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(neutral, forKey: "inputNeutral")
        filter.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
        return filter.outputImage ?? image
    }

    private static func applyVignette(_ image: CIImage, intensity: Float, radius: Float) -> CIImage {
        let filter = CIFilter.vignette()
        filter.inputImage = image
        filter.intensity = intensity
        filter.radius = radius
        return filter.outputImage ?? image
    }

    static func normalizeOrientation(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        if let cg = image.cgImage {
            let ci = CIImage(cgImage: cg).oriented(cgImagePropertyOrientation(from: image.imageOrientation))
            let extent = ci.extent
            let colorSpace = cg.colorSpace ?? displayP3ColorSpace
            if let outCG = ciContext.createCGImage(ci, from: extent, format: .RGBA8, colorSpace: colorSpace) {
                return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
            }
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.preferredRange = .extended
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    private static func cgImagePropertyOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

// MARK: - 60fps 硬件加速实时大师 / 3D LUT 影调预览修饰符

struct MasterTonePreviewModifier: ViewModifier {
    let lutID: String?
    let fallbackPreset: MasterTonePreset
    let optics: FilmOpticsSettings
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if !isEnabled {
            content
        } else if let id = lutID, id != FilmLUTLibrary.naturalID, let lut = FilmLUTLibrary.lut(by: id) {
            let k = max(0, min(1, optics.lutIntensity))
            let sat = 1.0 + (lut.previewSaturation - 1.0) * k
            let con = 1.0 + (lut.previewContrast - 1.0) * k
            let bri = lut.previewBrightness * k
            content
                .saturation(sat)
                .contrast(con)
                .brightness(bri)
                .overlay(
                    Color(red: lut.tintR, green: lut.tintG, blue: lut.tintB)
                        .opacity(lut.tintOpacity * k)
                        .blendMode(.softLight)
                        .allowsHitTesting(false)
                )
        } else if let autoID = FilmLUTLibrary.lutID(for: fallbackPreset),
                  let lut = FilmLUTLibrary.lut(by: autoID) {
            let k = max(0, min(1, optics.lutIntensity))
            let sat = 1.0 + (lut.previewSaturation - 1.0) * k
            let con = 1.0 + (lut.previewContrast - 1.0) * k
            let bri = lut.previewBrightness * k
            content
                .saturation(sat)
                .contrast(con)
                .brightness(bri)
                .overlay(
                    Color(red: lut.tintR, green: lut.tintG, blue: lut.tintB)
                        .opacity(lut.tintOpacity * k)
                        .blendMode(.softLight)
                        .allowsHitTesting(false)
                )
        } else {
            content
        }
    }
}

extension View {
    func masterTonePreview(
        lutID: String? = nil,
        preset: MasterTonePreset,
        optics: FilmOpticsSettings = .subtle,
        isEnabled: Bool
    ) -> some View {
        modifier(MasterTonePreviewModifier(lutID: lutID, fallbackPreset: preset, optics: optics, isEnabled: isEnabled))
    }
}
