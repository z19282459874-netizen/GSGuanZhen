import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation
import ImageIO
import Vision

/// DINOv2-Small 384 维 L2 归一化神经视觉外观指纹（单次余弦相似度比对 < 0.005 ms）
/// 用于在逆光、相似衣物路人穿插或短暂完全遮挡后，数学级精准识别并重连回同一拍摄主体。
struct VisualEmbedding: Equatable {
    let values: [Float]

    /// 计算与另一视觉指纹的余弦相似度 [0.0, 1.0]（值越高代表外观语义越一致）
    func cosineSimilarity(to other: VisualEmbedding) -> Double {
        let n = min(values.count, other.values.count)
        guard n > 0 else { return 0.0 }
        var dot: Float = 0.0
        for i in 0..<n {
            dot += values[i] * other.values[i]
        }
        return Double(max(0.0, min(1.0, dot)))
    }

    /// 慢速光影自适应融合（EMA 更新后重新做 L2 归一化，防止长期追踪外观漂移）
    func blended(with other: VisualEmbedding, alpha: Float) -> VisualEmbedding {
        let n = min(values.count, other.values.count)
        guard n > 0 else { return self }
        let inv = 1.0 - alpha
        var out = [Float](repeating: 0, count: n)
        var normSq: Float = 0.0
        for i in 0..<n {
            let v = values[i] * inv + other.values[i] * alpha
            out[i] = v
            normSq += v * v
        }
        let invNorm = 1.0 / sqrt(max(1e-8, normSq))
        for i in 0..<n {
            out[i] *= invNorm
        }
        return VisualEmbedding(values: out)
    }
}

/// GS Frame v8.0 端侧神经视觉 Re-ID 引擎（DINOv2-Small FP16，~43 MB，ANE 加速）
/// - 对锁定/主目标的裁剪区域提取 384 维全局语义 + 空间纹理融合指纹
/// - 支持温控/内存告警即时卸载，低负载按需唤醒，零阻塞 60–120Hz 取景主线
final class VisualReIDEngine {
    static let shared = VisualReIDEngine()

    private let modelLock = NSLock()
    private let extractLock = NSLock()
    private var visionModel: VNCoreMLModel?
    private var isLoading: Bool = false

    private lazy var ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])
    private var cropBuffer: CVPixelBuffer?
    private let inputSize: Int = 224

    var isLoaded: Bool {
        modelLock.lock()
        defer { modelLock.unlock() }
        return visionModel != nil
    }

    private init() {
        if ThermalPerformanceGovernor.shared.currentPolicySnapshot.enableNeuralReID {
            preloadAsync(delay: 0.55)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryRelief),
            name: ThermalPerformanceGovernor.memoryReliefNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleMemoryRelief() {
        let policy = ThermalPerformanceGovernor.shared.currentPolicySnapshot
        if !policy.enableNeuralReID {
            modelLock.lock()
            visionModel = nil
            modelLock.unlock()
        }
    }

    func preloadAsync(delay: TimeInterval = 0) {
        modelLock.lock()
        if visionModel != nil || isLoading {
            modelLock.unlock()
            return
        }
        isLoading = true
        modelLock.unlock()

        let work = { [weak self] in
            guard let self else { return }
            let url = Bundle.main.url(forResource: "SubjectReID", withExtension: "mlmodelc", subdirectory: "Models")
                ?? Bundle.main.url(forResource: "SubjectReID", withExtension: "mlmodelc")

            var loaded: VNCoreMLModel? = nil
            if let url {
                do {
                    let config = MLModelConfiguration()
                    config.computeUnits = .all
                    let mlModel = try MLModel(contentsOf: url, configuration: config)
                    loaded = try VNCoreMLModel(for: mlModel)
                } catch {
                    loaded = nil
                }
            }

            self.modelLock.lock()
            self.visionModel = loaded
            self.isLoading = false
            self.modelLock.unlock()
        }

        if delay > 0 {
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + delay, execute: work)
        } else {
            DispatchQueue.global(qos: .userInitiated).async(execute: work)
        }
    }

    /// 提取屏幕可见坐标系下 `screenBox` 区域内的 DINOv2-Small 384 维 L2 外观指纹
    func extractEmbedding(
        from pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        screenBox: CGRect,
        visibleSensorRect: CGRect
    ) -> VisualEmbedding? {
        guard ThermalPerformanceGovernor.shared.currentPolicySnapshot.enableNeuralReID else {
            return nil
        }

        modelLock.lock()
        let activeModel = visionModel
        let shouldLoad = (visionModel == nil && !isLoading)
        modelLock.unlock()

        if shouldLoad {
            preloadAsync()
        }
        guard let activeModel else { return nil }

        extractLock.lock()
        defer { extractLock.unlock() }

        guard let prepared = prepareCropBuffer(
            from: pixelBuffer,
            orientation: orientation,
            screenBox: screenBox,
            visibleSensorRect: visibleSensorRect
        ) else {
            return nil
        }

        let request = VNCoreMLRequest(model: activeModel)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cvPixelBuffer: prepared, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let multiArray = obs.featureValue.multiArrayValue else {
            return nil
        }

        return parseNormalizedEmbedding(multiArray)
    }

    private func ensureCropBuffer() -> CVPixelBuffer? {
        if let existing = cropBuffer { return existing }
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        var pb: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            inputSize,
            inputSize,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pb
        )
        if status == kCVReturnSuccess, let pb {
            cropBuffer = pb
            return pb
        }
        return nil
    }

    private func prepareCropBuffer(
        from pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        screenBox: CGRect,
        visibleSensorRect: CGRect
    ) -> CVPixelBuffer? {
        guard screenBox.width >= 0.025, screenBox.height >= 0.025,
              let targetBuffer = ensureCropBuffer() else {
            return nil
        }

        let oriented = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let fullExtent = oriented.extent
        guard fullExtent.width > 16, fullExtent.height > 16 else { return nil }

        // 稍微扩展 6% 边缘上下文以保留完整主体轮廓与服饰特征，同时裁剪在屏幕可见区域内
        let padX = screenBox.width * 0.06
        let padY = screenBox.height * 0.06
        let expandedScreen = CGRect(
            x: max(0.0, screenBox.minX - padX),
            y: max(0.0, screenBox.minY - padY),
            width: min(1.0, screenBox.maxX + padX) - max(0.0, screenBox.minX - padX),
            height: min(1.0, screenBox.maxY + padY) - max(0.0, screenBox.minY - padY)
        )

        let sensorBox = CGRect(
            x: visibleSensorRect.minX + expandedScreen.minX * visibleSensorRect.width,
            y: visibleSensorRect.minY + expandedScreen.minY * visibleSensorRect.height,
            width: expandedScreen.width * visibleSensorRect.width,
            height: expandedScreen.height * visibleSensorRect.height
        )

        // UIKit top-left -> CoreImage bottom-left
        let ciX = fullExtent.minX + max(0, min(0.98, sensorBox.minX)) * fullExtent.width
        let ciY = fullExtent.minY + (1.0 - max(0.02, min(1.0, sensorBox.maxY))) * fullExtent.height
        let ciW = max(0.02, min(1.0, sensorBox.width)) * fullExtent.width
        let ciH = max(0.02, min(1.0, sensorBox.height)) * fullExtent.height
        let cropRect = CGRect(x: ciX, y: ciY, width: ciW, height: ciH).intersection(fullExtent).integral
        guard cropRect.width >= 12, cropRect.height >= 12 else { return nil }

        let targetDim = CGFloat(inputSize)
        let sx = targetDim / cropRect.width
        let sy = targetDim / cropRect.height

        let cropped = oriented
            .cropped(to: cropRect)
            .transformed(by: CGAffineTransform(translationX: -cropRect.minX, y: -cropRect.minY))
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))

        let canvasRect = CGRect(x: 0, y: 0, width: targetDim, height: targetDim)
        ciContext.render(cropped, to: targetBuffer, bounds: canvasRect, colorSpace: CGColorSpaceCreateDeviceRGB())
        return targetBuffer
    }

    private func parseNormalizedEmbedding(_ array: MLMultiArray) -> VisualEmbedding? {
        let count = array.count
        guard count >= 64 else { return nil }

        var vals = [Float](repeating: 0, count: count)
        var normSq: Float = 0.0

        switch array.dataType {
        case .float32:
            let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: count)
            for i in 0..<count {
                let v = ptr[i]
                vals[i] = v
                normSq += v * v
            }
        case .float16:
            let ptr = array.dataPointer.bindMemory(to: UInt16.self, capacity: count)
            for i in 0..<count {
                let v = Self.float16ToFloat32(ptr[i])
                vals[i] = v
                normSq += v * v
            }
        default:
            for i in 0..<count {
                let v = array[i].floatValue
                vals[i] = v
                normSq += v * v
            }
        }

        guard normSq > 1e-8 else { return nil }
        let invNorm = 1.0 / sqrt(normSq)
        for i in 0..<count {
            vals[i] *= invNorm
        }
        return VisualEmbedding(values: vals)
    }

    private static func float16ToFloat32(_ h: UInt16) -> Float {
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
