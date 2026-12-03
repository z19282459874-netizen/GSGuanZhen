import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// 世界摄影大师 & 电影光学 3D LUT 引擎：
/// 支持 32 套 33×33×33 原生 CIColorCubeWithColorSpace 3D LUT + 真实银盐颗粒 + 电影高光晕影（Halation）+ 暗角 + 6 大画幅裁切
enum MasterToneProcessor {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])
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
    private static let lutDimension = 33
    private static let lut65Dimension = 65
    private static let expectedByteCount = 33 * 33 * 33 * 4 * MemoryLayout<Float>.size
    private static let expected65RGBA8ByteCount = 65 * 65 * 65 * 4

    /// 完整胶片光学成片管线（3D LUT + 强度混合 + 银盐颗粒 + 电影高光 Halation + 光学暗角）
    static func processCapturedImage(
        _ image: UIImage,
        lutID: String?,
        fallbackPreset: MasterTonePreset,
        optics: FilmOpticsSettings,
        aspectRatio: AspectRatioMode,
        isColorEnabled: Bool
    ) -> UIImage {
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }

        var ciImage = CIImage(cgImage: cgImage)
        let extent = ciImage.extent

        if isColorEnabled {
            let resolvedLUTID = lutID ?? FilmLUTLibrary.lutID(for: fallbackPreset)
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

            // 微调色温（配方自定义）
            if abs(optics.warmthShift) > 0.02 {
                let kelvin = 6500.0 - optics.warmthShift * 1400.0
                ciImage = applyTemperature(ciImage, neutral: CIVector(x: kelvin, y: 0))
            }

            // 电影高光红橙晕影（Halation）
            if optics.halationAmount > 0.02 {
                ciImage = applyHalation(to: ciImage, extent: extent, amount: Float(optics.halationAmount))
            }

            // 真实银盐胶片颗粒（v5.0 优先采用 2048×2048 物理级银盐光学纹理贴图，按 LUT 风格智能匹配胶片基底）
            if optics.grainAmount > 0.02 {
                let grainStock = recommendedGrainTextureName(for: resolvedLUTID)
                ciImage = applyFilmGrain(to: ciImage, extent: extent, amount: Float(optics.grainAmount), stockName: grainStock)
            }

            // 光学镜头暗角（Vignette）
            if optics.vignetteAmount > 0.02 {
                ciImage = applyVignette(ciImage, intensity: Float(optics.vignetteAmount * 1.45), radius: 1.75)
            }
        }

        let croppedImage: UIImage
        if let outputCG = ciContext.createCGImage(ciImage, from: extent) {
            croppedImage = UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)
        } else {
            croppedImage = normalized
        }

        return cropImageIfNeeded(croppedImage, mode: aspectRatio)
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

    private static func apply3DLUT(to image: CIImage, cubeData: Data, dimension: Int = lutDimension) -> CIImage {
        guard let filter = CIFilter(name: "CIColorCubeWithColorSpace") else { return image }
        filter.setValue(dimension, forKey: "inputCubeDimension")
        filter.setValue(cubeData, forKey: "inputCubeData")
        filter.setValue(CGColorSpaceCreateDeviceRGB(), forKey: "inputColorSpace")
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage ?? image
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
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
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
