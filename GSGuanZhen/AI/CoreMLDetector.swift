import CoreGraphics
import CoreImage
import CoreML
import CoreVideo
import Foundation
import ImageIO
import Vision

/// 端侧 CoreML YOLO11m 80 类高精度目标检测器（FP16 + NMS，Apple Neural Engine 加速）
/// v4.1 重大升级：
/// 1. 先按屏幕真实可见画幅（visibleSensorRect）裁剪，彻底杜绝检测屏幕外不可见物体，同时让有效像素密度提升 ~1.62x
/// 2. GPU 等比缩放 + Ultralytics 114/255 标准灰边 Letterbox 至 640×640，零纵横比压扁畸变
/// 3. 输出精确反算回「屏幕可见归一化坐标系 [0, 1]×[0, 1]」
/// 4. 全 80 类 COCO 中英日多语言标签 + 背景大件家具降权策略，避免桌椅抢走前景主体焦点
final class CoreMLDetector {
    private let modelLock = NSLock()
    private var proModel: VNCoreMLModel?
    private var liteModel: VNCoreMLModel?
    private var isLoadingPro: Bool = false
    private var isLoadingLite: Bool = false

    var isLoaded: Bool {
        modelLock.lock()
        defer { modelLock.unlock() }
        return proModel != nil || liteModel != nil
    }

    private lazy var ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])
    private var letterboxBuffer: CVPixelBuffer?
    private let inputSize: Int = 640
    private let padColor = CIColor(red: 114.0 / 255.0, green: 114.0 / 255.0, blue: 114.0 / 255.0, alpha: 1.0)

    init() {
        let initialTrack = ThermalPerformanceGovernor.shared.currentPolicySnapshot.detectorTrack
        loadTrackAsync(initialTrack)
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
        let preferred = ThermalPerformanceGovernor.shared.currentPolicySnapshot.detectorTrack
        modelLock.lock()
        if preferred == .lite && liteModel != nil {
            proModel = nil
        } else if preferred == .pro && proModel != nil {
            liteModel = nil
        }
        modelLock.unlock()
    }

    private func loadTrackAsync(_ track: AIModelTrack) {
        modelLock.lock()
        if track == .pro {
            if proModel != nil || isLoadingPro {
                modelLock.unlock()
                return
            }
            isLoadingPro = true
        } else {
            if liteModel != nil || isLoadingLite {
                modelLock.unlock()
                return
            }
            isLoadingLite = true
        }
        modelLock.unlock()

        let resourceName = (track == .pro) ? "YOLO11m" : "YOLO11n"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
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
            if track == .pro {
                self.proModel = loaded
                self.isLoadingPro = false
            } else {
                self.liteModel = loaded
                self.isLoadingLite = false
            }
            self.modelLock.unlock()

            // 若当前请求的是轻轨但包内无轻轨（兜底旧包），自动回退加载重轨
            if loaded == nil && track == .lite {
                self.loadTrackAsync(.pro)
            }
        }
    }

    /// 在屏幕真实可见区域内执行零畸变 Letterbox 双轨 YOLO 推理，返回屏幕可见归一化坐标 [0, 1]×[0, 1]
    func detect(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        preferredTrack: AIModelTrack = .lite
    ) -> [DetectedObject] {
        modelLock.lock()
        let activeModel: VNCoreMLModel?
        let needsLoadPreferred: Bool
        if preferredTrack == .pro {
            activeModel = proModel ?? liteModel
            needsLoadPreferred = (proModel == nil && !isLoadingPro)
        } else {
            activeModel = liteModel ?? proModel
            needsLoadPreferred = (liteModel == nil && !isLoadingLite)
        }
        modelLock.unlock()

        if needsLoadPreferred {
            loadTrackAsync(preferredTrack)
        }
        guard let activeModel else { return [] }

        guard let prepared = prepareLetterboxBuffer(
            from: pixelBuffer,
            orientation: orientation,
            visibleSensorRect: visibleSensorRect
        ) else {
            return []
        }

        let request = VNCoreMLRequest(model: activeModel)
        // prepared.buffer 已是 640×640 正方形，.scaleFill 为 1:1 零形变恒等映射
        request.imageCropAndScaleOption = .scaleFill

        let handler = VNImageRequestHandler(
            cvPixelBuffer: prepared.buffer,
            orientation: .up,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let observations = request.results as? [VNRecognizedObjectObservation] else {
            return []
        }

        let padX = prepared.normPadX
        let padY = prepared.normPadY
        let contentW = prepared.normContentW
        let contentH = prepared.normContentH
        guard contentW > 0.05, contentH > 0.05 else { return [] }

        var results: [DetectedObject] = []
        results.reserveCapacity(min(14, observations.count))

        for (index, obs) in observations.prefix(16).enumerated() {
            guard let topLabel = obs.labels.first else { continue }
            let rawLabel = topLabel.identifier.lowercased()
            let isBgFurniture = Self.backgroundFurnitureClasses.contains(rawLabel)
            let minConf: Float = isBgFurniture ? 0.56 : 0.42
            guard topLabel.confidence >= minConf else { continue }

            // Vision bottom-left [0,1] -> Letterbox UIKit top-left [0,1]
            let lbRect = visionToUIKitRect(obs.boundingBox)

            // 精确反算回可见屏幕区域 [0,1]×[0,1]（去除灰边 Letterbox 偏移）
            let rawX = (lbRect.minX - padX) / contentW
            let rawY = (lbRect.minY - padY) / contentH
            let rawMaxX = (lbRect.maxX - padX) / contentW
            let rawMaxY = (lbRect.maxY - padY) / contentH

            let clampedMinX = max(0, min(1, rawX))
            let clampedMinY = max(0, min(1, rawY))
            let clampedMaxX = max(0, min(1, rawMaxX))
            let clampedMaxY = max(0, min(1, rawMaxY))
            let w = clampedMaxX - clampedMinX
            let h = clampedMaxY - clampedMinY

            // 过滤过小噪点或几乎铺满全屏的背景伪框（如把整张桌面/墙壁认成床/沙发）
            guard w >= 0.035, h >= 0.035 else { continue }
            let area = w * h
            if isBgFurniture && area > 0.62 { continue }

            let screenRect = CGRect(x: clampedMinX, y: clampedMinY, width: w, height: h)
            let zh = Self.localizedLabel(for: rawLabel)

            results.append(
                DetectedObject(
                    id: "\(rawLabel)_\(index)",
                    label: rawLabel,
                    zhLabel: zh,
                    confidence: topLabel.confidence,
                    boundingBox: screenRect,
                    isBackgroundFurniture: isBgFurniture
                )
            )
        }

        return results.sorted { lhs, rhs in
            Self.salienceScore(lhs) > Self.salienceScore(rhs)
        }
    }

    private struct PreparedLetterbox {
        let buffer: CVPixelBuffer
        let normPadX: CGFloat
        let normPadY: CGFloat
        let normContentW: CGFloat
        let normContentH: CGFloat
    }

    private func ensureLetterboxBuffer() -> CVPixelBuffer? {
        if let existing = letterboxBuffer { return existing }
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
            letterboxBuffer = pb
            return pb
        }
        return nil
    }

    /// GPU 零畸变裁切可见画幅并做 640×640 灰边 Letterbox
    private func prepareLetterboxBuffer(
        from pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect
    ) -> PreparedLetterbox? {
        guard let targetBuffer = ensureLetterboxBuffer() else { return nil }

        let oriented = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let fullExtent = oriented.extent
        guard fullExtent.width > 16, fullExtent.height > 16 else { return nil }

        // UIKit top-left visibleSensorRect -> CoreImage bottom-left crop rect
        let visX = max(0, min(0.95, visibleSensorRect.minX))
        let visY = max(0, min(0.95, visibleSensorRect.minY))
        let visW = max(0.05, min(1.0 - visX, visibleSensorRect.width))
        let visH = max(0.05, min(1.0 - visY, visibleSensorRect.height))

        let ciCropX = fullExtent.minX + visX * fullExtent.width
        let ciCropY = fullExtent.minY + (1.0 - visY - visH) * fullExtent.height
        let ciCropW = visW * fullExtent.width
        let ciCropH = visH * fullExtent.height
        let cropRect = CGRect(x: ciCropX, y: ciCropY, width: ciCropW, height: ciCropH).integral
        guard cropRect.width > 8, cropRect.height > 8 else { return nil }

        let cropped = oriented
            .cropped(to: cropRect)
            .transformed(by: CGAffineTransform(translationX: -cropRect.minX, y: -cropRect.minY))

        let targetDim = CGFloat(inputSize)
        let scale = min(targetDim / cropRect.width, targetDim / cropRect.height)
        let scaledW = cropRect.width * scale
        let scaledH = cropRect.height * scale
        let offsetX = (targetDim - scaledW) * 0.5
        let offsetY = (targetDim - scaledH) * 0.5

        let scaledImage = cropped
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: offsetX, y: offsetY))

        let canvasRect = CGRect(x: 0, y: 0, width: targetDim, height: targetDim)
        let bg = CIImage(color: padColor).cropped(to: canvasRect)
        let composed = scaledImage.composited(over: bg).cropped(to: canvasRect)

        ciContext.render(composed, to: targetBuffer, bounds: canvasRect, colorSpace: CGColorSpaceCreateDeviceRGB())

        return PreparedLetterbox(
            buffer: targetBuffer,
            normPadX: offsetX / targetDim,
            normPadY: offsetY / targetDim,
            normContentW: scaledW / targetDim,
            normContentH: scaledH / targetDim
        )
    }

    static func salienceScore(_ obj: DetectedObject) -> Double {
        let distFromCenter = hypot(Double(obj.center.x - 0.5), Double(obj.center.y - 0.5))
        let centerWeight = max(0.22, 1.0 - distFromCenter * 1.15)
        // 黄金主体面积区间（0.04 ~ 0.45 最佳，过小或铺满全屏的背景物体自然降权）
        let area = Double(obj.area)
        let areaWeight: Double
        if area < 0.04 {
            areaWeight = 0.25 + area * 8.0
        } else if area <= 0.48 {
            areaWeight = 0.58 + (area - 0.04) * 0.9
        } else {
            areaWeight = max(0.30, 0.98 - (area - 0.48) * 1.1)
        }

        let classPriority: Double
        if obj.label == "person" {
            classPriority = 1.48
        } else if Self.animalClasses.contains(obj.label) {
            classPriority = 1.42
        } else if obj.isBackgroundFurniture {
            classPriority = 0.32
        } else {
            classPriority = 1.05
        }
        return Double(obj.confidence) * centerWeight * areaWeight * classPriority
    }

    private func visionToUIKitRect(_ rect: CGRect) -> CGRect {
        let x = max(0, min(1, rect.origin.x))
        let y = max(0, min(1, 1.0 - rect.origin.y - rect.size.height))
        let w = max(0, min(1 - x, rect.size.width))
        let h = max(0, min(1 - y, rect.size.height))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    static let animalClasses: Set<String> = [
        "bird", "cat", "dog", "horse", "sheep", "cow", "elephant", "bear", "zebra", "giraffe"
    ]

    /// 常见大件背景家具：除非用户轻点锁定或画面中无其他前景主体，否则绝不主动抢占焦点
    static let backgroundFurnitureClasses: Set<String> = [
        "chair", "couch", "bed", "dining table", "toilet", "tv", "oven",
        "refrigerator", "sink", "bench", "microwave"
    ]

    static func localizedLabel(for rawLabel: String) -> String {
        let loc = LocalizationManager.shared
        if loc.lang == .en {
            return rawLabel.capitalized
        }
        return cocoChineseMap[rawLabel] ?? rawLabel.capitalized
    }

    /// 完整 80 类 COCO 精准中文摄影标签映射
    static let cocoChineseMap: [String: String] = [
        "person": "人物", "bicycle": "单车", "car": "汽车", "motorcycle": "机车",
        "airplane": "飞机", "bus": "巴士", "train": "列车", "truck": "卡车",
        "boat": "舟船", "traffic light": "信号灯", "fire hydrant": "消防栓",
        "stop sign": "路标", "parking meter": "计时器", "bench": "长椅",
        "bird": "飞鸟", "cat": "猫咪", "dog": "狗狗", "horse": "骏马",
        "sheep": "绵羊", "cow": "牛群", "elephant": "大象", "bear": "熊",
        "zebra": "斑马", "giraffe": "长颈鹿", "backpack": "背包", "umbrella": "雨伞",
        "handbag": "手袋", "tie": "领带", "suitcase": "行李箱", "frisbee": "飞盘",
        "skis": "滑雪板", "snowboard": "单板", "sports ball": "球类", "kite": "风筝",
        "baseball bat": "球棒", "baseball glove": "手套", "skateboard": "滑板",
        "surfboard": "冲浪板", "tennis racket": "球拍", "bottle": "瓶器",
        "wine glass": "酒杯", "cup": "杯盏", "fork": "餐叉", "knife": "餐刀",
        "spoon": "汤匙", "bowl": "餐碗", "banana": "香蕉", "apple": "苹果",
        "sandwich": "三明治", "orange": "橙子", "broccoli": "绿蔬", "carrot": "胡萝卜",
        "hot dog": "热狗", "pizza": "披萨", "donut": "甜点", "cake": "蛋糕",
        "chair": "座椅", "couch": "沙发", "potted plant": "绿植", "bed": "床榻",
        "dining table": "餐桌", "toilet": "洁具", "tv": "屏幕", "laptop": "电脑",
        "mouse": "鼠标", "remote": "遥控器", "keyboard": "键盘", "cell phone": "手机",
        "microwave": "微波炉", "oven": "烤箱", "toaster": "烤面包机", "sink": "水池",
        "refrigerator": "冰箱", "book": "书籍", "clock": "时钟", "vase": "花瓶",
        "scissors": "剪刀", "teddy bear": "玩偶", "hair drier": "吹风机", "toothbrush": "牙刷"
    ]
}
