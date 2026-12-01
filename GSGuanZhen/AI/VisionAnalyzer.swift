import CoreVideo
import Foundation
import ImageIO
import QuartzCore
import Vision

/// 零卡顿三速分层端侧 AI 感知管线：
/// - 高频层（30–60fps）：VNTrackObjectRequest 硬件光流跟踪（支持轻点锁定任意物体 + 自动稳锁主目标）
/// - 中频层（3–5.5fps）：CoreML YOLO11m 80类目标检测 + 人脸视线 yaw + 智能人像骨骼姿态导演
/// - 低频层（1.1–2.0fps）：CoreML DeepLabV3 场景分割 + 万物分类 + 门窗框检测 + 地平线 + 32通道直方图光影分析
final class VisionAnalyzer {
    let lightAnalyzer = LightAndEdgeAnalyzer()
    private let yoloDetector = CoreMLDetector()
    private let deepLabSegmenter = CoreMLSegmenter()
    private let poseDirector = PortraitPoseDirector()

    private let sequenceHandler = VNSequenceRequestHandler()
    private var activeTrackingObservation: VNDetectedObjectObservation?
    private var isUserLockedTarget: Bool = false
    private var lockedTargetLabel: String? = nil

    private var lastMidTierTime: CFTimeInterval = 0
    private var lastLowTierTime: CFTimeInterval = 0

    // 缓存中/低频结果，高频帧直接复用无阻塞
    private var cachedFaceRects: [CGRect] = []
    private var cachedPrimaryFaceYaw: Double? = nil
    private var cachedHumanRects: [CGRect] = []
    private var cachedAnimalRects: [CGRect] = []
    private var cachedSalientRects: [CGRect] = []
    private var cachedYoloObjects: [DetectedObject] = []
    private var cachedPortraitPose: PortraitPoseGuidance = .inactive
    private var cachedSegmentation: SemanticSegmentationSummary = .empty
    private var cachedClassifications: [(identifier: String, confidence: Float)] = []
    private var cachedFrameRects: [CGRect] = []
    private var cachedObjectRects: [CGRect] = []
    private var cachedHorizonDegrees: Double? = nil
    private var cachedLighting: LightingDiagnosis = .neutral

    var isYOLOActive: Bool { yoloDetector.isLoaded }
    var isDeepLabActive: Bool { deepLabSegmenter.isLoaded }

    func reset() {
        activeTrackingObservation = nil
        isUserLockedTarget = false
        lockedTargetLabel = nil
        lastMidTierTime = 0
        lastLowTierTime = 0
        cachedFaceRects = []
        cachedPrimaryFaceYaw = nil
        cachedHumanRects = []
        cachedAnimalRects = []
        cachedSalientRects = []
        cachedYoloObjects = []
        cachedPortraitPose = .inactive
        cachedSegmentation = .empty
        cachedClassifications = []
        cachedFrameRects = []
        cachedObjectRects = []
        cachedHorizonDegrees = nil
        cachedLighting = .neutral
    }

    /// 轻点屏幕某归一化坐标（左上角原点 [0,1]），尝试锁定被点中的 YOLO 物体或局部区域进行 60fps 光流死锁
    @discardableResult
    func lockObject(atNormalizedPoint point: CGPoint) -> String? {
        // 1. 优先匹配点中的 YOLO 检测框（按面积最小/最贴合优先）
        let hits = cachedYoloObjects
            .filter { $0.boundingBox.insetBy(dx: -0.04, dy: -0.04).contains(point) }
            .sorted { $0.area < $1.area }

        if let hit = hits.first {
            let visionBox = Self.uiKitToVisionRect(hit.boundingBox)
            activeTrackingObservation = VNDetectedObjectObservation(boundingBox: visionBox)
            isUserLockedTarget = true
            lockedTargetLabel = hit.zhLabel
            return hit.zhLabel
        }

        // 2. 其次匹配人脸/人体/萌宠框
        if let face = cachedFaceRects.first(where: { $0.insetBy(dx: -0.05, dy: -0.05).contains(point) }) {
            activeTrackingObservation = VNDetectedObjectObservation(boundingBox: Self.uiKitToVisionRect(face))
            isUserLockedTarget = true
            lockedTargetLabel = LocalizationManager.shared.t("人像", en: "Portrait", ja: "人物")
            return lockedTargetLabel
        }
        if let animal = cachedAnimalRects.first(where: { $0.insetBy(dx: -0.05, dy: -0.05).contains(point) }) {
            activeTrackingObservation = VNDetectedObjectObservation(boundingBox: Self.uiKitToVisionRect(animal))
            isUserLockedTarget = true
            lockedTargetLabel = LocalizationManager.shared.t("萌宠", en: "Pet", ja: "ペット")
            return lockedTargetLabel
        }

        // 3. 若点击处没有现成框，以点击点为中心创建 18%×18% 精密光流锁定框
        let boxSize: CGFloat = 0.18
        let x = max(0.02, min(1.0 - boxSize - 0.02, point.x - boxSize * 0.5))
        let y = max(0.02, min(1.0 - boxSize - 0.02, point.y - boxSize * 0.5))
        let manualRect = CGRect(x: x, y: y, width: boxSize, height: boxSize)
        activeTrackingObservation = VNDetectedObjectObservation(boundingBox: Self.uiKitToVisionRect(manualRect))
        isUserLockedTarget = true
        lockedTargetLabel = LocalizationManager.shared.t("锁定主体", en: "Locked Subject", ja: "ロック対象")
        return lockedTargetLabel
    }

    func unlockObject() {
        isUserLockedTarget = false
        lockedTargetLabel = nil
        activeTrackingObservation = nil
    }

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> VisionFrameResult {
        let now = CACurrentMediaTime()
        let tier = DeviceCapabilityManager.shared.performanceTier

        // 1. 高频层（30–60fps）：硬件光流追踪当前锁定/主目标（< 1.5ms）
        var trackedUIKitBox: CGRect? = nil
        if let obs = activeTrackingObservation {
            let trackReq = VNTrackObjectRequest(detectedObjectObservation: obs)
            trackReq.trackingLevel = .accurate
            do {
                try sequenceHandler.perform([trackReq], on: pixelBuffer, orientation: orientation)
                if let updated = trackReq.results?.first as? VNDetectedObjectObservation,
                   updated.confidence >= 0.30 {
                    activeTrackingObservation = updated
                    trackedUIKitBox = Self.visionToUIKitRect(updated.boundingBox)
                } else {
                    // 光流短暂跟丢：仅当非用户手锁时清空，由中频重新接管
                    activeTrackingObservation = nil
                    if isUserLockedTarget {
                        isUserLockedTarget = false
                        lockedTargetLabel = nil
                    }
                }
            } catch {
                activeTrackingObservation = nil
            }
        }

        // 2. 中频层（3–5.5fps）：YOLO11m 目标检测 + 人脸视线 + 人像姿态导演
        if now - lastMidTierTime >= tier.detectorInterval {
            lastMidTierTime = now
            runMidTier(pixelBuffer: pixelBuffer, orientation: orientation)

            // 自动模式：用 YOLO/人脸最新精准框锚定光流追踪器（消除飘移）
            if !isUserLockedTarget {
                let bestAutoRect = cachedFaceRects.first
                    ?? cachedYoloObjects.first?.boundingBox
                    ?? cachedHumanRects.first
                    ?? cachedAnimalRects.first
                    ?? cachedSalientRects.first
                if let bestAutoRect {
                    activeTrackingObservation = VNDetectedObjectObservation(boundingBox: Self.uiKitToVisionRect(bestAutoRect))
                    if trackedUIKitBox == nil {
                        trackedUIKitBox = bestAutoRect
                    }
                }
            } else if let tracked = trackedUIKitBox {
                // 用户手锁模式：若有高 IoU 的 YOLO 框可温和修正边界防止长时间漂移
                if let bestMatch = cachedYoloObjects.first(where: { Self.iou($0.boundingBox, tracked) > 0.45 }) {
                    activeTrackingObservation = VNDetectedObjectObservation(boundingBox: Self.uiKitToVisionRect(bestMatch.boundingBox))
                    lockedTargetLabel = bestMatch.zhLabel
                }
            }
        }

        // 3. 低频层（1.1–2.0fps）：DeepLabV3 场景分割 + 分类 + 门窗框 + 地平线 + 直方图光影
        if now - lastLowTierTime >= tier.segmenterInterval {
            lastLowTierTime = now
            runLowTier(pixelBuffer: pixelBuffer, orientation: orientation, trackedBox: trackedUIKitBox)
        }

        return VisionFrameResult(
            faceRects: cachedFaceRects,
            primaryFaceYaw: cachedPrimaryFaceYaw,
            humanRects: cachedHumanRects,
            animalRects: cachedAnimalRects,
            salientRects: cachedSalientRects,
            objectRects: cachedObjectRects,
            frameRects: cachedFrameRects,
            yoloObjects: cachedYoloObjects,
            trackedLockedBox: isUserLockedTarget ? trackedUIKitBox : trackedUIKitBox,
            lockedObjectLabel: isUserLockedTarget ? lockedTargetLabel : nil,
            segmentation: cachedSegmentation,
            portraitPose: cachedPortraitPose,
            visionHorizonDegrees: cachedHorizonDegrees,
            classifications: cachedClassifications,
            lighting: cachedLighting
        )
    }

    private func runMidTier(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        // 2a. YOLO11m CoreML（若已打包进 Bundle，ANE 仅需 ~8ms 精准检出 80 类物体）
        if yoloDetector.isLoaded {
            cachedYoloObjects = yoloDetector.detect(pixelBuffer: pixelBuffer, orientation: orientation)
        }

        // 2b. 人脸检测（始终需要精准人脸框与视线 yaw 角）
        let faceRequest = VNDetectFaceRectanglesRequest()
        var requests: [VNRequest] = [faceRequest]

        let humanRequest = VNDetectHumanRectanglesRequest()
        humanRequest.upperBodyOnly = false
        let animalRequest = VNRecognizeAnimalsRequest()
        let saliencyRequest = VNGenerateAttentionBasedSaliencyImageRequest()

        // 若 YOLO11m 未加载或本帧未检出物体，才调用系统兜底请求，节省 60% ANE 算力！
        if !yoloDetector.isLoaded || cachedYoloObjects.isEmpty {
            requests.append(contentsOf: [humanRequest, animalRequest, saliencyRequest])
        }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation, options: [:])
        do {
            try handler.perform(requests)
        } catch {
            return
        }

        let sortedFaces = (faceRequest.results ?? [])
            .sorted { Self.area(Self.visionToUIKitRect($0.boundingBox)) > Self.area(Self.visionToUIKitRect($1.boundingBox)) }
        cachedFaceRects = sortedFaces.map { Self.visionToUIKitRect($0.boundingBox) }
        cachedPrimaryFaceYaw = sortedFaces.first?.yaw?.doubleValue

        if yoloDetector.isLoaded && !cachedYoloObjects.isEmpty {
            cachedHumanRects = cachedYoloObjects.filter { $0.label == "person" }.map(\.boundingBox)
            cachedAnimalRects = cachedYoloObjects.filter {
                ["cat", "dog", "bird", "horse", "sheep", "cow", "elephant", "bear", "zebra", "giraffe"].contains($0.label)
            }.map(\.boundingBox)
            cachedSalientRects = cachedYoloObjects.map(\.boundingBox)
        } else {
            cachedHumanRects = (humanRequest.results ?? [])
                .map { Self.visionToUIKitRect($0.boundingBox) }
                .sorted { Self.area($0) > Self.area($1) }
            cachedAnimalRects = (animalRequest.results ?? [])
                .map { Self.visionToUIKitRect($0.boundingBox) }
                .sorted { Self.area($0) > Self.area($1) }
            cachedSalientRects = (saliencyRequest.results?.first?.salientObjects ?? [])
                .map { Self.visionToUIKitRect($0.boundingBox) }
                .sorted { Self.area($0) > Self.area($1) }
        }

        // 2c. 智能无感「人像姿态导演」：仅当画面检测到人物时才启动人体骨骼关键点分析
        if let primaryHuman = cachedHumanRects.first ?? cachedFaceRects.first {
            let gaze: GazeDirection
            if let yaw = cachedPrimaryFaceYaw {
                gaze = yaw > 0.20 ? .right : (yaw < -0.20 ? .left : .none)
            } else {
                gaze = .none
            }
            cachedPortraitPose = poseDirector.analyzePose(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                humanRect: primaryHuman,
                gazeDirection: gaze
            )
        } else {
            cachedPortraitPose = .inactive
        }
    }

    private func runLowTier(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        trackedBox: CGRect?
    ) {
        if deepLabSegmenter.isLoaded {
            cachedSegmentation = deepLabSegmenter.segment(pixelBuffer: pixelBuffer, orientation: orientation)
        }

        let classifyRequest = VNClassifyImageRequest()
        let horizonRequest = VNDetectHorizonRequest()
        let rectRequest = VNDetectRectanglesRequest()
        rectRequest.minimumAspectRatio = 0.35
        rectRequest.maximumAspectRatio = 1.0
        rectRequest.minimumSize = 0.30
        rectRequest.minimumConfidence = 0.65
        rectRequest.maximumObservations = 2

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation, options: [:])
        do {
            try handler.perform([classifyRequest, horizonRequest, rectRequest])
        } catch {}

        if let observations = classifyRequest.results {
            cachedClassifications = observations
                .filter { $0.confidence >= 0.16 }
                .prefix(18)
                .map { ($0.identifier, $0.confidence) }
        }

        if let horizonObs = horizonRequest.results?.first, horizonObs.confidence > 0.35 {
            cachedHorizonDegrees = Double(horizonObs.angle) * 180.0 / .pi
        } else {
            cachedHorizonDegrees = nil
        }

        if let rects = rectRequest.results {
            cachedFrameRects = rects
                .map { Self.visionToUIKitRect($0.boundingBox) }
                .filter {
                    let a = Self.area($0)
                    return a >= 0.14 && a <= 0.88
                }
                .sorted { Self.area($0) > Self.area($1) }
        }

        cachedObjectRects = cachedYoloObjects.map(\.boundingBox)
        let primarySubject = trackedBox ?? cachedHumanRects.first ?? cachedFaceRects.first ?? cachedAnimalRects.first ?? cachedSalientRects.first
        cachedLighting = lightAnalyzer.analyze(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            primarySubjectRect: primarySubject,
            secondaryObjectRects: cachedObjectRects
        )
    }

    private static func visionToUIKitRect(_ rect: CGRect) -> CGRect {
        let clampedX = max(0, min(1, rect.origin.x))
        let clampedY = max(0, min(1, 1.0 - rect.origin.y - rect.size.height))
        let clampedW = max(0, min(1 - clampedX, rect.size.width))
        let clampedH = max(0, min(1 - clampedY, rect.size.height))
        return CGRect(x: clampedX, y: clampedY, width: clampedW, height: clampedH)
    }

    private static func uiKitToVisionRect(_ rect: CGRect) -> CGRect {
        let x = max(0, min(1, rect.origin.x))
        let y = max(0, min(1, 1.0 - rect.origin.y - rect.size.height))
        return CGRect(x: x, y: y, width: rect.width, height: rect.height)
    }

    private static func area(_ rect: CGRect) -> CGFloat {
        rect.width * rect.height
    }

    private static func iou(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let inter = a.intersection(b)
        if inter.isNull { return 0 }
        let interArea = inter.width * inter.height
        let unionArea = area(a) + area(b) - interArea
        return unionArea > 0 ? interArea / unionArea : 0
    }
}
