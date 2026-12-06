import CoreGraphics
import CoreML
import CoreVideo
import Foundation
import ImageIO
import Vision

/// 端侧 CoreML 三轨 DeepLabV3 像素级语义场景分割引擎（ResNet101 512² / ResNet50 384² / MobileNetV3-L 320²）：
/// 计算天空 / 人物 / 植物 / 水陆地平线位置，为山海与留白构图提供像素级依据
final class CoreMLSegmenter {
    private let modelLock = NSLock()
    private var ultraModel: VNCoreMLModel?
    private var proModel: VNCoreMLModel?
    private var liteModel: VNCoreMLModel?
    private var isLoadingUltra: Bool = false
    private var isLoadingPro: Bool = false
    private var isLoadingLite: Bool = false

    var isLoaded: Bool {
        modelLock.lock()
        defer { modelLock.unlock() }
        return ultraModel != nil || proModel != nil || liteModel != nil
    }

    init() {
        let initialTrack = ThermalPerformanceGovernor.shared.currentPolicySnapshot.segmenterTrack
        loadTrackAsync(initialTrack, delay: 0.35)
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
        let preferred = ThermalPerformanceGovernor.shared.currentPolicySnapshot.segmenterTrack
        modelLock.lock()
        switch preferred {
        case .lite:
            if liteModel != nil {
                ultraModel = nil
                proModel = nil
            }
        case .pro:
            if proModel != nil {
                ultraModel = nil
                liteModel = nil
            }
        case .ultra:
            if ultraModel != nil {
                proModel = nil
                liteModel = nil
            }
        }
        modelLock.unlock()
    }

    private func loadTrackAsync(_ track: AIModelTrack, delay: TimeInterval = 0) {
        modelLock.lock()
        switch track {
        case .ultra:
            if ultraModel != nil || isLoadingUltra {
                modelLock.unlock()
                return
            }
            isLoadingUltra = true
        case .pro:
            if proModel != nil || isLoadingPro {
                modelLock.unlock()
                return
            }
            isLoadingPro = true
        case .lite:
            if liteModel != nil || isLoadingLite {
                modelLock.unlock()
                return
            }
            isLoadingLite = true
        }
        modelLock.unlock()

        let resourceName: String
        switch track {
        case .ultra: resourceName = "DeepLabV3Ultra"
        case .pro: resourceName = "DeepLabV3"
        case .lite: resourceName = "DeepLabV3Lite"
        }

        let work = { [weak self] in
            guard let self else { return }
            let modelURL = Bundle.main.url(forResource: resourceName, withExtension: "mlmodelc", subdirectory: "Models")
                ?? Bundle.main.url(forResource: resourceName, withExtension: "mlmodelc")

            var loaded: VNCoreMLModel? = nil
            if let modelURL {
                do {
                    let config = MLModelConfiguration()
                    config.computeUnits = .all
                    let mlModel = try MLModel(contentsOf: modelURL, configuration: config)
                    loaded = try VNCoreMLModel(for: mlModel)
                } catch {
                    loaded = nil
                }
            }

            self.modelLock.lock()
            switch track {
            case .ultra:
                self.ultraModel = loaded
                self.isLoadingUltra = false
                if loaded != nil { self.proModel = nil }
            case .pro:
                self.proModel = loaded
                self.isLoadingPro = false
                if loaded != nil { self.ultraModel = nil }
            case .lite:
                self.liteModel = loaded
                self.isLoadingLite = false
                if loaded != nil && ThermalPerformanceGovernor.shared.currentPolicySnapshot.segmenterTrack == .lite {
                    self.ultraModel = nil
                }
            }
            self.modelLock.unlock()

            if loaded == nil {
                if track == .ultra {
                    self.loadTrackAsync(.pro)
                } else if track == .lite {
                    self.loadTrackAsync(.pro)
                }
            }
        }

        if delay > 0 {
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + delay, execute: work)
        } else {
            DispatchQueue.global(qos: .utility).async(execute: work)
        }
    }

    func segment(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleVisionROI: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1),
        preferredTrack: AIModelTrack = .lite
    ) -> SemanticSegmentationSummary {
        modelLock.lock()
        let activeModel: VNCoreMLModel?
        let needsLoadPreferred: Bool
        switch preferredTrack {
        case .ultra:
            activeModel = ultraModel ?? proModel ?? liteModel
            needsLoadPreferred = (ultraModel == nil && !isLoadingUltra)
        case .pro:
            activeModel = proModel ?? liteModel ?? ultraModel
            needsLoadPreferred = (proModel == nil && !isLoadingPro)
        case .lite:
            activeModel = liteModel ?? proModel ?? ultraModel
            needsLoadPreferred = (liteModel == nil && !isLoadingLite)
        }
        modelLock.unlock()

        if needsLoadPreferred {
            loadTrackAsync(preferredTrack)
        }
        guard let activeModel else { return .empty }

        let request = VNCoreMLRequest(model: activeModel)
        request.imageCropAndScaleOption = .scaleFill
        request.regionOfInterest = visibleVisionROI

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return .empty
        }

        guard let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let multiArray = obs.featureValue.multiArrayValue else {
            return .empty
        }

        return summarize(multiArray: multiArray)
    }

    /// 降采样遍历语义分类图（PASCAL VOC 21 类：0=背景/天/地, 15=人物, 16=植物, 4=船, 6/7=交通, 其它=前景物体）
    private func summarize(multiArray: MLMultiArray) -> SemanticSegmentationSummary {
        let shape = multiArray.shape.map { $0.intValue }
        guard shape.count >= 2 else { return .empty }

        let h: Int
        let w: Int
        if shape.count == 2 {
            h = shape[0]
            w = shape[1]
        } else {
            h = shape[shape.count - 2]
            w = shape[shape.count - 1]
        }
        guard h > 16, w > 16 else { return .empty }

        let stepY = max(1, h / 32)
        let stepX = max(1, w / 32)

        var total = 0.0
        var personCount = 0.0
        var plantCount = 0.0
        var upperBgCount = 0.0
        var lowerBgCount = 0.0
        var rowFgDensity = [Double](repeating: 0, count: 32)
        var rowSamples = [Double](repeating: 0, count: 32)

        let strideY = multiArray.strides[shape.count - 2].intValue
        let strideX = multiArray.strides[shape.count - 1].intValue

        let isInt32 = (multiArray.dataType == .int32)
        let int32Ptr = isInt32 ? multiArray.dataPointer.assumingMemoryBound(to: Int32.self) : nil

        var rowIdx = 0
        var y = 0
        while y < h && rowIdx < 32 {
            var x = 0
            while x < w {
                let offset = y * strideY + x * strideX
                let cls: Int
                if let ptr = int32Ptr {
                    cls = Int(ptr[offset])
                } else {
                    cls = multiArray[offset].intValue
                }

                total += 1.0
                rowSamples[rowIdx] += 1.0

                if cls == 15 {
                    personCount += 1.0
                    rowFgDensity[rowIdx] += 1.0
                } else if cls == 16 {
                    plantCount += 1.0
                    rowFgDensity[rowIdx] += 1.0
                } else if cls != 0 {
                    rowFgDensity[rowIdx] += 1.0
                } else {
                    if rowIdx < 14 {
                        upperBgCount += 1.0
                    } else {
                        lowerBgCount += 1.0
                    }
                }
                x += stepX
            }
            rowIdx += 1
            y += stepY
        }

        guard total > 0 else { return .empty }

        // 寻找由上往下前景密度骤升的行，作为视觉地平线/山脊线参考
        var bestHorizonY: CGFloat? = nil
        var bestJump = 0.20
        for r in 4..<26 {
            let prev = rowSamples[r - 1] > 0 ? rowFgDensity[r - 1] / rowSamples[r - 1] : 0
            let curr = rowSamples[r] > 0 ? rowFgDensity[r] / rowSamples[r] : 0
            let jump = curr - prev
            if jump > bestJump {
                bestJump = jump
                bestHorizonY = CGFloat(r) / 32.0
            }
        }

        // 注意：DeepLabV3 (PASCAL VOC 21 类) 中 class 0 是所有非前景通用背景（含白纸/墙面/桌面/地面/天空），
        // 绝不能把上半部分 class 0 误算为天空（否则室内白纸/天花板会误报「晴空 / 霞光天幕」）。
        // 真实天空识别交由 Apple Vision VNClassifyImageRequest 千类语义 + 室内互斥门控精准判断。
        let skyRatio = 0.0
        let groundRatio = lowerBgCount / total
        let personRatio = personCount / total
        let vegRatio = plantCount / total
        let archRatio = max(0, 1.0 - (upperBgCount + lowerBgCount) / total - personRatio - vegRatio)

        return SemanticSegmentationSummary(
            skyRatio: skyRatio,
            groundOrWaterRatio: groundRatio,
            personRatio: personRatio,
            vegetationRatio: vegRatio,
            architectureRatio: archRatio,
            estimatedHorizonY: bestHorizonY
        )
    }
}
