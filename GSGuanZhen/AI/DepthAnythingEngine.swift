import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreML
import Foundation
import UIKit
import Vision

/// Depth Anything V2 单目 3D 相对深度结果（0.0 = 最远背景，1.0 = 最近前景）
struct DepthMapResult {
    let width: Int
    let height: Int
    let values: [Float]

    /// 查询归一化屏幕/图像坐标（左上角原点 [0, 1]×[0, 1]）处的 3D 相对深度
    func depthAt(normalizedPoint point: CGPoint) -> Float {
        guard width > 0, height > 0, values.count == width * height else { return 0.5 }
        let cx = max(0, min(width - 1, Int(round(point.x * CGFloat(width - 1)))))
        let cy = max(0, min(height - 1, Int(round(point.y * CGFloat(height - 1)))))
        // 5×5 局部中值均值采样，抗单点噪点
        var sum: Float = 0
        var count: Float = 0
        for dy in -2...2 {
            let y = max(0, min(height - 1, cy + dy))
            for dx in -2...2 {
                let x = max(0, min(width - 1, cx + dx))
                sum += values[y * width + x]
                count += 1
            }
        }
        return count > 0 ? (sum / count) : values[cy * width + cx]
    }

    /// 生成科学配色 3D 深度热力可视化图（远景深海蓝 → 中景湖冰蓝 → 近景暖琥珀金）
    func generateHeatmapImage(targetSize: CGSize? = nil) -> UIImage? {
        guard width > 0, height > 0, values.count == width * height else { return nil }
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for i in 0..<(width * height) {
            let d = max(0.0, min(1.0, values[i]))
            let r: Float
            let g: Float
            let b: Float
            if d < 0.35 {
                let t = d / 0.35
                r = 10 + t * 24
                g = 22 + t * 88
                b = 58 + t * 130
            } else if d < 0.70 {
                let t = (d - 0.35) / 0.35
                r = 34 + t * 105
                g = 110 + t * 110
                b = 188 + t * 48
            } else {
                let t = (d - 0.70) / 0.30
                r = 139 + t * 116
                g = 220 - t * 30
                b = 236 - t * 135
            }
            let base = i * 4
            rgba[base] = UInt8(max(0, min(255, r)))
            rgba[base + 1] = UInt8(max(0, min(255, g)))
            rgba[base + 2] = UInt8(max(0, min(255, b)))
            rgba[base + 3] = 255
        }

        let cfData = Data(rgba) as CFData
        guard let provider = CGDataProvider(data: cfData),
              let cg = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              ) else {
            return nil
        }

        if let targetSize, targetSize.width > 16, targetSize.height > 16 {
            let ci = CIImage(cgImage: cg)
            let sx = targetSize.width / CGFloat(width)
            let sy = targetSize.height / CGFloat(height)
            let scaled = ci.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            let ctx = CIContext(options: [.useSoftwareRenderer: false])
            if let outCG = ctx.createCGImage(scaled, from: CGRect(origin: .zero, size: targetSize)) {
                return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
            }
        }
        return UIImage(cgImage: cg, scale: 1.0, orientation: .up)
    }
}

/// GS Frame v8.0 双精度离线单目 3D 景深引擎（Depth Anything V2 Base 518×518 + Small 392×392）：
/// - 旗舰/高端芯片优先使用 518×518 Base 模型获取发丝与树叶级精细景深边界，热保护或低内存时无缝切至 Small
/// - 严格按需懒加载 + 18 秒无操作自动卸载归还 RAM，退出暗房立即清空，确保取景器零常驻内存负担
final class DepthAnythingEngine {
    static let shared = DepthAnythingEngine()

    private let modelLock = NSLock()
    private var visionModel: VNCoreMLModel?
    private var loadedIsBase: Bool = false
    private var autoUnloadWorkItem: DispatchWorkItem?
    private let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryRelief),
            name: ThermalPerformanceGovernor.memoryReliefNotification,
            object: nil
        )
    }

    @objc private func handleMemoryRelief() {
        unloadModel()
    }

    var isModelAvailableOnDisk: Bool {
        locateBaseModelURL() != nil || locateSmallModelURL() != nil
    }

    /// 退出暗房或静置超时后主动释放 CoreML 权重，将 ~190 MB 内存瞬间归还给 60–120fps 取景管线
    func unloadModel() {
        modelLock.lock()
        autoUnloadWorkItem?.cancel()
        autoUnloadWorkItem = nil
        visionModel = nil
        loadedIsBase = false
        modelLock.unlock()
    }

    private func scheduleAutoUnload() {
        modelLock.lock()
        autoUnloadWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.unloadModel()
        }
        autoUnloadWorkItem = item
        modelLock.unlock()
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 18.0, execute: item)
    }

    private func locateBaseModelURL() -> URL? {
        Bundle.main.url(forResource: "DepthAnythingV2Base", withExtension: "mlmodelc", subdirectory: "Models")
            ?? Bundle.main.url(forResource: "DepthAnythingV2Base", withExtension: "mlmodelc")
    }

    private func locateSmallModelURL() -> URL? {
        Bundle.main.url(forResource: "DepthAnythingV2", withExtension: "mlmodelc", subdirectory: "Models")
            ?? Bundle.main.url(forResource: "DepthAnythingV2", withExtension: "mlmodelc")
    }

    private func shouldUseBasePrecision() -> Bool {
        let tier = DeviceCapabilityManager.shared.performanceTier
        let thermal = ThermalPerformanceGovernor.shared.thermalState
        guard tier != .standard else { return false }
        guard thermal == .nominal || thermal == .fair else { return false }
        return locateBaseModelURL() != nil
    }

    private func loadModelIfNeeded() -> VNCoreMLModel? {
        let wantBase = shouldUseBasePrecision()

        modelLock.lock()
        if let cached = visionModel, loadedIsBase == wantBase {
            modelLock.unlock()
            return cached
        }
        // 切换精度时先释放旧模型，绝不双模型同时驻留内存
        visionModel = nil
        loadedIsBase = false
        modelLock.unlock()

        let url = wantBase ? (locateBaseModelURL() ?? locateSmallModelURL()) : (locateSmallModelURL() ?? locateBaseModelURL())
        guard let url else { return nil }
        let isBaseLoaded = url.lastPathComponent.contains("Base")

        do {
            let config = MLModelConfiguration()
            config.computeUnits = .all
            let mlModel = try MLModel(contentsOf: url, configuration: config)
            let vnModel = try VNCoreMLModel(for: mlModel)
            modelLock.lock()
            visionModel = vnModel
            loadedIsBase = isBaseLoaded
            modelLock.unlock()
            return vnModel
        } catch {
            return nil
        }
    }

    /// 对输入照片执行 Depth Anything V2 3D 单目深度推理（旗舰机自动启用 518×518 Base 高精模型，用完自动计时释放）
    func estimateDepth(for image: UIImage) -> DepthMapResult? {
        guard let model = loadModelIfNeeded() else { return nil }
        defer { scheduleAutoUnload() }
        let normalized = MasterToneProcessor.normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return nil }

        let request = VNCoreMLRequest(model: model)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let multiArray = obs.featureValue.multiArrayValue else {
            return nil
        }

        return parseDepthMultiArray(multiArray)
    }

    private func parseDepthMultiArray(_ array: MLMultiArray) -> DepthMapResult? {
        let shape = array.shape.map { $0.intValue }
        let height: Int
        let width: Int
        if shape.count == 2 {
            height = shape[0]
            width = shape[1]
        } else if shape.count >= 3 {
            height = shape[shape.count - 2]
            width = shape[shape.count - 1]
        } else {
            return nil
        }

        let total = width * height
        guard total > 0 else { return nil }

        var values = [Float](repeating: 0, count: total)
        var minV: Float = .greatestFiniteMagnitude
        var maxV: Float = -.greatestFiniteMagnitude

        switch array.dataType {
        case .float32:
            let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: total)
            for i in 0..<total {
                let v = ptr[i]
                values[i] = v
                if v < minV { minV = v }
                if v > maxV { maxV = v }
            }
        case .float16:
            let ptr = array.dataPointer.bindMemory(to: UInt16.self, capacity: total)
            for i in 0..<total {
                let v = float16ToFloat32(ptr[i])
                values[i] = v
                if v < minV { minV = v }
                if v > maxV { maxV = v }
            }
        default:
            for i in 0..<total {
                let v = array[i].floatValue
                values[i] = v
                if v < minV { minV = v }
                if v > maxV { maxV = v }
            }
        }

        let span = max(1e-5, maxV - minV)
        for i in 0..<total {
            values[i] = (values[i] - minV) / span
        }

        return DepthMapResult(width: width, height: height, values: values)
    }

    /// 基于 3D 连续深度图渲染真实光学渐进景深（前景清晰 → 中景微柔 → 远景奶油虚化）
    /// - focusPoint: 归一化对焦点（左上角原点 [0, 1]×[0, 1]）
    /// - apertureFStop: 连续虚拟光圈（1.0 ~ 16.0，越小虚化越强烈）
    func renderContinuousBokeh(
        image: UIImage,
        depth: DepthMapResult,
        focusPoint: CGPoint,
        apertureFStop: Double
    ) -> UIImage {
        let clampedF = max(1.0, min(16.0, apertureFStop))
        guard clampedF < 11.5 else { return image }

        let normalized = MasterToneProcessor.normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }
        let inputCI = CIImage(cgImage: cgImage)
        let extent = inputCI.extent
        guard extent.width > 64, extent.height > 64 else { return image }

        let targetDepth = depth.depthAt(normalizedPoint: focusPoint)
        // 光圈越小，清晰景深容差越窄，弥散圆 CoC 增长越陡峭
        let strength = Float(max(0.0, min(1.0, (12.0 - clampedF) / 11.0)))
        let dofDeadzone: Float = 0.045 + (1.0 - strength) * 0.14
        let cocGain: Float = 1.65 + strength * 1.45

        var maskBytes = [UInt8](repeating: 0, count: depth.width * depth.height)
        for i in 0..<depth.values.count {
            let dist = abs(depth.values[i] - targetDepth)
            let rawCoc = max(0.0, (dist - dofDeadzone) * cocGain)
            let smoothCoc = min(1.0, pow(rawCoc, 1.15))
            maskBytes[i] = UInt8(max(0, min(255, smoothCoc * 255.0)))
        }

        guard let maskCG = makeGrayscaleCGImage(bytes: maskBytes, width: depth.width, height: depth.height) else {
            return image
        }

        let rawMaskCI = CIImage(cgImage: maskCG)
        let sx = extent.width / CGFloat(depth.width)
        let sy = extent.height / CGFloat(depth.height)
        let scaledMask = rawMaskCI
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            .cropped(to: extent)

        // 轻柔平滑 CoC 遮罩，消除深度图网格锯齿
        let smoothRadius = Float(max(2.0, max(extent.width, extent.height) * 0.0045))
        let maskBlur = CIFilter.gaussianBlur()
        maskBlur.inputImage = scaledMask.clampedToExtent()
        maskBlur.radius = smoothRadius
        let softMask = (maskBlur.outputImage ?? scaledMask).cropped(to: extent)

        let maxBlurRadius = Float(max(5.0, max(extent.width, extent.height) * 0.0155 * CGFloat(strength)))

        let outputCI: CIImage
        if let varBlur = CIFilter(name: "CIMaskedVariableBlur") {
            varBlur.setValue(inputCI.clampedToExtent(), forKey: kCIInputImageKey)
            varBlur.setValue(softMask, forKey: "inputMask")
            varBlur.setValue(maxBlurRadius, forKey: kCIInputRadiusKey)
            outputCI = (varBlur.outputImage ?? inputCI).cropped(to: extent)
        } else {
            // 极罕见兜底：分段平滑混合
            let disc = CIFilter.gaussianBlur()
            disc.inputImage = inputCI.clampedToExtent()
            disc.radius = maxBlurRadius * 0.85
            let blurred = (disc.outputImage ?? inputCI).cropped(to: extent)
            let blend = CIFilter.blendWithMask()
            blend.inputImage = blurred
            blend.backgroundImage = inputCI
            blend.maskImage = softMask
            outputCI = (blend.outputImage ?? inputCI).cropped(to: extent)
        }

        guard let outCG = ciContext.createCGImage(outputCI, from: extent) else {
            return image
        }
        return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
    }

    private func makeGrayscaleCGImage(bytes: [UInt8], width: Int, height: Int) -> CGImage? {
        let cfData = Data(bytes) as CFData
        guard let provider = CGDataProvider(data: cfData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private func float16ToFloat32(_ h: UInt16) -> Float {
        let sign = UInt32((h & 0x8000) >> 15)
        let exp = UInt32((h & 0x7C00) >> 10)
        let frac = UInt32(h & 0x03FF)
        if exp == 0 {
            if frac == 0 { return Float(bitPattern: sign << 31) }
            var f = frac
            var e: Int32 = -14
            while (f & 0x0400) == 0 {
                f <<= 1
                e -= 1
            }
            f &= 0x03FF
            let bits = (sign << 31) | (UInt32(e + 127) << 23) | (f << 13)
            return Float(bitPattern: bits)
        } else if exp == 31 {
            let bits = (sign << 31) | 0x7F800000 | (frac << 13)
            return Float(bitPattern: bits)
        }
        let bits = (sign << 31) | ((exp + 112) << 23) | (frac << 13)
        return Float(bitPattern: bits)
    }
}
