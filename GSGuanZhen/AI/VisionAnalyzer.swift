import CoreVideo
import Foundation
import ImageIO
import QuartzCore
import Vision

/// GS 观帧 v4.1 旗舰三速融合感知管线（全链路统一屏幕可见归一化坐标系 [0, 1]×[0, 1]）：
/// - 高频层（30–60fps）：硬件光流（干净重建 SequenceHandler）+ 60Hz 陀螺仪运镜补偿 + ByteTrack One-Euro 滤波
/// - 中频层（3–5.5fps）：可见画幅 114 灰边零畸变 YOLO11m + 人脸眼部关键点 + iOS 17+ 任意前景主体像素抠图 + 姿态导演
/// - 低频层（1.1–2.0fps）：可见画幅 DeepLabV3 场景分割 + 万物语义分类 + 门窗外框 + 地平线 + 32 通道直方图
final class VisionAnalyzer {
    let lightAnalyzer = LightAndEdgeAnalyzer()
    private let yoloDetector = CoreMLDetector()
    private let foregroundDetector = ForegroundSubjectDetector()
    private let deepLabSegmenter = CoreMLSegmenter()
    private let poseDirector = PortraitPoseDirector()
    private let subjectTracker = SubjectTracker()

    private var sequenceHandler = VNSequenceRequestHandler()
    private var activeTrackingObservation: VNDetectedObjectObservation?

    private var lastMidTierTime: CFTimeInterval = 0
    private var lastForegroundTime: CFTimeInterval = 0
    private var lastLowTierTime: CFTimeInterval = 0
    private var lastAestheticTime: CFTimeInterval = 0
    private var midTierTickCounter: Int = 0
    private var lastPrimaryAnchor: CGPoint? = nil

    // 千类场景美学模型（AestheticSceneNet）独立后台低频异步调度，零阻塞 60fps 取景
    private let aestheticQueue = DispatchQueue(label: "com.gs.guanzhen.aesthetic.live", qos: .utility)
    private let aestheticLock = NSLock()
    private var isAestheticRunning: Bool = false
    private var cachedAestheticDiagnosis: AestheticSceneDiagnosis = .empty

    // 中/低频缓存（全部已转换至屏幕可见归一化坐标系 [0, 1]×[0, 1]）
    private var cachedFaces: [DetectedFace] = []
    private var cachedFaceRects: [CGRect] = []
    private var cachedPrimaryFaceYaw: Double? = nil
    private var cachedHumanRects: [CGRect] = []
    private var cachedAnimalRects: [CGRect] = []
    private var cachedSalientRects: [CGRect] = []
    private var cachedYoloObjects: [DetectedObject] = []
    private var cachedForegroundSubjects: [ForegroundSubject] = []
    private var cachedPortraitPose: PortraitPoseGuidance = .inactive
    private var cachedSegmentation: SemanticSegmentationSummary = .empty
    private var cachedClassifications: [(identifier: String, confidence: Float)] = []
    private var cachedFrameRects: [CGRect] = []
    private var cachedObjectRects: [CGRect] = []
    private var cachedHorizonDegrees: Double? = nil
    private var cachedLighting: LightingDiagnosis = .neutral

    var isYOLOActive: Bool { yoloDetector.isLoaded }
    var isDeepLabActive: Bool { deepLabSegmenter.isLoaded }

    func updateSensitivity(_ sensitivity: AITrackingSensitivity) {
        subjectTracker.applySensitivity(sensitivity)
    }

    func reset() {
        sequenceHandler = VNSequenceRequestHandler()
        activeTrackingObservation = nil
        subjectTracker.reset()
        lastMidTierTime = 0
        lastForegroundTime = 0
        lastLowTierTime = 0
        lastAestheticTime = 0
        aestheticLock.lock()
        cachedAestheticDiagnosis = .empty
        aestheticLock.unlock()
        cachedFaces = []
        cachedFaceRects = []
        cachedPrimaryFaceYaw = nil
        cachedHumanRects = []
        cachedAnimalRects = []
        cachedSalientRects = []
        cachedYoloObjects = []
        cachedForegroundSubjects = []
        cachedPortraitPose = .inactive
        cachedSegmentation = .empty
        cachedClassifications = []
        cachedFrameRects = []
        cachedObjectRects = []
        cachedHorizonDegrees = nil
        cachedLighting = .neutral
    }

    /// 轻点屏幕可见归一化坐标（左上角原点 [0, 1]×[0, 1]），瞬时锁定被点中物体或新建精密光流框
    @discardableResult
    func lockObject(atScreenPoint point: CGPoint, visibleSensorRect: CGRect) -> String? {
        let now = CACurrentMediaTime()
        if let state = subjectTracker.lockAtScreenPoint(point, timestamp: now) {
            reseedOpticalFlow(screenBox: state.boundingBox, visibleSensorRect: visibleSensorRect)
            return state.label
        }
        return nil
    }

    func unlockObject() {
        subjectTracker.unlock()
        activeTrackingObservation = nil
        sequenceHandler = VNSequenceRequestHandler()
    }

    /// 变焦/切换镜头瞬间调用：清空旧镜头残留光流金字塔并保护锁定目标不乱飞
    func handleZoomTransition() {
        activeTrackingObservation = nil
        sequenceHandler = VNSequenceRequestHandler()
        subjectTracker.notifyZoomTransition(timestamp: CACurrentMediaTime())
    }

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        motion: MotionSnapshot,
        zoomFactor: CGFloat
    ) -> VisionFrameResult {
        let now = CACurrentMediaTime()
        let policy = ThermalPerformanceGovernor.shared.currentPolicySnapshot
        let safeVis = Self.sanitizedVisibleRect(visibleSensorRect)
        let visionROI = Self.uiKitToVisionRect(safeVis)

        // 0. 若刚双击屏幕新建了手动锁框：优先用 iOS 17+ 像素级前景抠图精修真实轮廓与质心，再补采核心色彩指纹
        if let lockCenter = subjectTracker.pendingManualLockCenter {
            let fallbackName = Self.bestSemanticSubjectLabel(from: cachedClassifications)
            let fgSubjects = foregroundDetector.detect(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleSensorRect: safeVis,
                semanticFallbackLabel: fallbackName
            )
            let matchedFG = fgSubjects
                .filter { subj in
                    let area = subj.boundingBox.width * subj.boundingBox.height
                    guard area >= 0.015 && area <= 0.65 else { return false }
                    if subj.boundingBox.insetBy(dx: -0.02, dy: -0.02).contains(lockCenter) {
                        return true
                    }
                    return hypot(subj.maskCentroid.x - lockCenter.x, subj.maskCentroid.y - lockCenter.y) < 0.12
                }
                .sorted { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) }
                .first

            if let refinedBox = subjectTracker.applyMaskRefinementIfNeeded(
                subject: matchedFG,
                signatureExtractor: { screenBox in
                    ColorSignature.extract(
                        from: pixelBuffer,
                        orientation: orientation,
                        screenBox: screenBox,
                        visibleSensorRect: safeVis
                    )
                },
                timestamp: now
            ) {
                reseedOpticalFlow(screenBox: refinedBox, visibleSensorRect: safeVis)
            }
        }

        subjectTracker.capturePendingSignatureIfNeeded { screenBox in
            ColorSignature.extract(
                from: pixelBuffer,
                orientation: orientation,
                screenBox: screenBox,
                visibleSensorRect: safeVis
            )
        }

        if policy.enableNeuralReID {
            subjectTracker.capturePendingEmbeddingIfNeeded { screenBox in
                VisualReIDEngine.shared.extractEmbedding(
                    from: pixelBuffer,
                    orientation: orientation,
                    screenBox: screenBox,
                    visibleSensorRect: safeVis
                )
            }
        }

        // 1. 高频层（20–30fps）：硬件光流追踪当前主目标（手动死锁启用 .accurate 最高精度）
        var opticalFlowScreenBox: CGRect? = nil
        var opticalFlowSignature: ColorSignature? = nil
        if let obs = activeTrackingObservation {
            let trackReq = VNTrackObjectRequest(detectedObjectObservation: obs)
            trackReq.trackingLevel = subjectTracker.hasUserLock ? .accurate : .fast
            do {
                try sequenceHandler.perform([trackReq], on: pixelBuffer, orientation: orientation)
                if let updated = trackReq.results?.first as? VNDetectedObjectObservation,
                   updated.confidence >= 0.34 {
                    activeTrackingObservation = updated
                    let sensorUIKit = Self.visionToUIKitRect(updated.boundingBox)
                    let mappedBox = Self.sensorToScreenRect(sensorUIKit, visibleSensorRect: safeVis)
                    opticalFlowScreenBox = mappedBox
                    if subjectTracker.hasUserLock {
                        opticalFlowSignature = ColorSignature.extract(
                            from: pixelBuffer,
                            orientation: orientation,
                            screenBox: mappedBox,
                            visibleSensorRect: safeVis
                        )
                    }
                } else {
                    activeTrackingObservation = nil
                }
            } catch {
                activeTrackingObservation = nil
            }
        }

        // 2. 中频层与低频层严格错峰（由冰芯温控中枢动态调度频率与轻重双轨模型，彻底杜绝单帧尖峰卡顿与过热！）
        var isDetectorTick = false
        if now - lastMidTierTime >= policy.detectorInterval {
            lastMidTierTime = now
            isDetectorTick = true
            midTierTickCounter += 1
            runMidTier(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleSensorRect: safeVis,
                visibleVisionROI: visionROI,
                now: now,
                detectorTrack: policy.detectorTrack
            )
        }

        // 3. 高频 ByteTrack 步进：融合陀螺仪 + 防劫持光流 + One-Euro 自适应滤波
        let (primarySubject, needsReseedBox, invalidateFlow) = subjectTracker.stepHighFrequency(
            timestamp: now,
            opticalFlowScreenBox: opticalFlowScreenBox,
            opticalFlowSignature: opticalFlowSignature,
            motion: motion,
            zoomFactor: zoomFactor
        )

        // 3b. 向冰芯温控中枢喂入机身角速度与画面主体位移，驱动「静止巡航 + 16ms 瞬时唤醒」
        let angularSpeed = hypot(motion.pitchRate, motion.yawRate)
        let subjectDisp: Double
        if let anchor = primarySubject?.anchor {
            if let prev = lastPrimaryAnchor {
                subjectDisp = hypot(Double(anchor.x - prev.x), Double(anchor.y - prev.y))
            } else {
                subjectDisp = 0.02
            }
            lastPrimaryAnchor = anchor
        } else {
            lastPrimaryAnchor = nil
            subjectDisp = 0.0
        }
        ThermalPerformanceGovernor.shared.updateMotionActivity(
            angularSpeed: angularSpeed,
            subjectDisplacement: subjectDisp,
            hasUserLockedTarget: subjectTracker.hasUserLock,
            timestamp: now
        )

        if invalidateFlow {
            activeTrackingObservation = nil
            sequenceHandler = VNSequenceRequestHandler()
        } else if let reseedBox = needsReseedBox {
            reseedOpticalFlow(screenBox: reseedBox, visibleSensorRect: safeVis)
        } else if isDetectorTick, let primary = primarySubject {
            if let flowBox = opticalFlowScreenBox {
                let drift = hypot(flowBox.midX - primary.boundingBox.midX, flowBox.midY - primary.boundingBox.midY)
                if drift > 0.032 {
                    reseedOpticalFlow(screenBox: primary.boundingBox, visibleSensorRect: safeVis)
                }
            } else {
                reseedOpticalFlow(screenBox: primary.boundingBox, visibleSensorRect: safeVis)
            }
        }

        // 4. 低频层（与中频严格错峰：仅在非检测帧执行，动态双轨 DeepLabV3 / DeepLabV3Lite）
        if !isDetectorTick, now - lastLowTierTime >= policy.segmenterInterval {
            lastLowTierTime = now
            runLowTier(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleSensorRect: safeVis,
                visibleVisionROI: visionROI,
                primaryScreenBox: primarySubject?.boundingBox,
                segmenterTrack: policy.segmenterTrack
            )
        }

        // 5. 超低频后台千类场景美学感知（按温控策略自动走 MobileNetV3Lite 或 EfficientNet-V2-M，零阻塞）
        if policy.enableAestheticLive,
           !isDetectorTick,
           now - lastAestheticTime >= policy.aestheticInterval,
           AestheticSceneAnalyzer.shared.isLoaded {
            aestheticLock.lock()
            let canRun = !isAestheticRunning
            if canRun {
                isAestheticRunning = true
                lastAestheticTime = now
            }
            aestheticLock.unlock()

            if canRun {
                let aesTrack = policy.aestheticTrack
                aestheticQueue.async { [weak self] in
                    let diag = AestheticSceneAnalyzer.shared.analyze(
                        pixelBuffer: pixelBuffer,
                        orientation: orientation,
                        preferredTrack: aesTrack
                    )
                    guard let self else { return }
                    self.aestheticLock.lock()
                    if !diag.atmosphereTitle.isEmpty {
                        self.cachedAestheticDiagnosis = diag
                    }
                    self.isAestheticRunning = false
                    self.aestheticLock.unlock()
                }
            }
        }

        aestheticLock.lock()
        let currentAesthetic = cachedAestheticDiagnosis
        aestheticLock.unlock()

        return VisionFrameResult(
            timestamp: now,
            isDetectorTick: isDetectorTick,
            faceRects: cachedFaceRects,
            detectedFaces: cachedFaces,
            primaryFaceYaw: cachedPrimaryFaceYaw,
            humanRects: cachedHumanRects,
            animalRects: cachedAnimalRects,
            salientRects: cachedSalientRects,
            objectRects: cachedObjectRects,
            frameRects: cachedFrameRects,
            yoloObjects: cachedYoloObjects,
            foregroundSubjects: cachedForegroundSubjects,
            primaryTrackedSubject: primarySubject,
            trackedLockedBox: primarySubject?.boundingBox,
            lockedObjectLabel: (primarySubject?.isUserLocked == true) ? primarySubject?.label : nil,
            segmentation: cachedSegmentation,
            portraitPose: cachedPortraitPose,
            visionHorizonDegrees: cachedHorizonDegrees,
            classifications: cachedClassifications,
            lighting: cachedLighting,
            aestheticDiagnosis: currentAesthetic
        )
    }

    private func reseedOpticalFlow(screenBox: CGRect, visibleSensorRect: CGRect) {
        // 每次切换或重锚目标时创建干净的 VNSequenceRequestHandler，彻底根治 Apple Vision 运动金字塔残留跳点
        sequenceHandler = VNSequenceRequestHandler()
        let sensorBox = Self.screenToSensorRect(screenBox, visibleSensorRect: visibleSensorRect)
        let visionBox = Self.uiKitToVisionRect(sensorBox)
        guard visionBox.width > 0.015, visionBox.height > 0.015 else {
            activeTrackingObservation = nil
            return
        }
        activeTrackingObservation = VNDetectedObjectObservation(boundingBox: visionBox)
    }

    private func runMidTier(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        visibleVisionROI: CGRect,
        now: CFTimeInterval,
        detectorTrack: AIModelTrack
    ) {
        // 2a. 可见画幅无畸变 114 灰边 Letterbox 双轨 YOLO（直接返回屏幕可见坐标 [0,1]）
        if yoloDetector.isLoaded {
            cachedYoloObjects = yoloDetector.detect(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleSensorRect: visibleSensorRect,
                preferredTrack: detectorTrack
            )
        }

        // 2b. 人脸与精确眼部关键点检测（仅限可见画幅 ROI，杜绝抓到屏幕边缘外的人脸）
        let faceLandmarksReq = VNDetectFaceLandmarksRequest()
        faceLandmarksReq.regionOfInterest = visibleVisionROI

        var requests: [VNRequest] = [faceLandmarksReq]

        let humanRequest = VNDetectHumanRectanglesRequest()
        humanRequest.upperBodyOnly = false
        humanRequest.regionOfInterest = visibleVisionROI

        let animalRequest = VNRecognizeAnimalsRequest()
        animalRequest.regionOfInterest = visibleVisionROI

        if !yoloDetector.isLoaded {
            requests.append(contentsOf: [humanRequest, animalRequest])
        }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation, options: [:])
        do {
            try handler.perform(requests)
        } catch {
            // 不中断已有的 YOLO 结果
        }

        // 提取人脸边界框 + 精确左右眼中心点
        let rawFaces = faceLandmarksReq.results ?? []
        let mappedFaces: [DetectedFace] = rawFaces.compactMap { obs in
            let sensorFace = Self.visionToUIKitRect(obs.boundingBox)
            let screenFace = Self.sensorToScreenRect(sensorFace, visibleSensorRect: visibleSensorRect)
            guard screenFace.width >= 0.03, screenFace.height >= 0.03 else { return nil }

            let eyeResult = Self.extractScreenEyeAnchor(
                observation: obs,
                sensorFaceRect: sensorFace,
                screenFaceRect: screenFace,
                visibleSensorRect: visibleSensorRect
            )
            return DetectedFace(
                boundingBox: screenFace,
                eyeAnchor: eyeResult.point,
                hasPreciseEyeLandmark: eyeResult.isPrecise,
                yaw: obs.yaw?.doubleValue
            )
        }.sorted { Self.area($0.boundingBox) > Self.area($1.boundingBox) }

        cachedFaces = mappedFaces
        cachedFaceRects = mappedFaces.map(\.boundingBox)
        cachedPrimaryFaceYaw = mappedFaces.first?.yaw

        if yoloDetector.isLoaded {
            cachedHumanRects = cachedYoloObjects.filter { $0.label == "person" }.map(\.boundingBox)
            cachedAnimalRects = cachedYoloObjects.filter { CoreMLDetector.animalClasses.contains($0.label) }.map(\.boundingBox)
        } else {
            cachedHumanRects = (humanRequest.results ?? [])
                .map { Self.sensorToScreenRect(Self.visionToUIKitRect($0.boundingBox), visibleSensorRect: visibleSensorRect) }
                .filter { $0.width >= 0.03 && $0.height >= 0.03 }
                .sorted { Self.area($0) > Self.area($1) }
            cachedAnimalRects = (animalRequest.results ?? [])
                .map { Self.sensorToScreenRect(Self.visionToUIKitRect($0.boundingBox), visibleSensorRect: visibleSensorRect) }
                .filter { $0.width >= 0.03 && $0.height >= 0.03 }
                .sorted { Self.area($0) > Self.area($1) }
        }

        // 2c. iOS 17+ 任意前景主体像素抠图引擎（只要画面中央 28% 半径内无人脸且无高置信度非家具 YOLO 物体，即启用前景抠图）
        let hasCenterNonFurnitureYOLO = cachedYoloObjects.contains {
            !$0.isBackgroundFurniture && hypot($0.center.x - 0.5, $0.center.y - 0.5) < 0.28
        }
        if mappedFaces.isEmpty && !hasCenterNonFurnitureYOLO {
            if now - lastForegroundTime >= 0.50 {
                lastForegroundTime = now
                let fallbackName = Self.bestSemanticSubjectLabel(from: cachedClassifications)
                cachedForegroundSubjects = foregroundDetector.detect(
                    pixelBuffer: pixelBuffer,
                    orientation: orientation,
                    visibleSensorRect: visibleSensorRect,
                    semanticFallbackLabel: fallbackName
                )
            }
        } else if !cachedForegroundSubjects.isEmpty {
            cachedForegroundSubjects = []
        }

        cachedSalientRects = cachedForegroundSubjects.map(\.boundingBox)

        // 2d. 汇总多引擎候选目标（附带零开销色彩指纹 + 按需 DINOv2-Small 384D 神经外观指纹）送入 ByteTrack 持久化追踪器
        let shouldExtractReID = ThermalPerformanceGovernor.shared.currentPolicySnapshot.enableNeuralReID
            && (subjectTracker.hasActiveNeuralTarget || subjectTracker.hasUserLock)
            && VisualReIDEngine.shared.isLoaded
        let candidates = buildUnifiedCandidates(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            visibleSensorRect: visibleSensorRect,
            extractNeuralReID: shouldExtractReID
        )
        subjectTracker.updateDetections(candidates, timestamp: now)

        // 2e. 人像骨骼姿态导演（仅当画面有人物且隔拍运行 ~1.5fps，兼顾姿态指导与流畅度）
        if let primaryHuman = cachedHumanRects.first ?? cachedFaceRects.first {
            if midTierTickCounter % 2 == 0 {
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
            }
        } else {
            cachedPortraitPose = .inactive
        }
    }

    /// 融合「精准人眼 + 三轨 YOLO 80类 + iOS 17+ 任意前景像素质心」为统一 ByteTrack 候选池（附色彩 + 按需 DINOv2 神经外观指纹）
    private func buildUnifiedCandidates(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        extractNeuralReID: Bool
    ) -> [DetectionCandidate] {
        var candidates: [DetectionCandidate] = []
        let loc = LocalizationManager.shared
        var reIDBudget = extractNeuralReID ? 4 : 0

        func signature(for screenBox: CGRect) -> ColorSignature? {
            ColorSignature.extract(
                from: pixelBuffer,
                orientation: orientation,
                screenBox: screenBox,
                visibleSensorRect: visibleSensorRect
            )
        }

        func neuralEmbedding(for screenBox: CGRect, isBgFurniture: Bool) -> VisualEmbedding? {
            guard reIDBudget > 0, !isBgFurniture else { return nil }
            let area = screenBox.width * screenBox.height
            guard area >= 0.006, area <= 0.78 else { return nil }
            reIDBudget -= 1
            return VisualReIDEngine.shared.extractEmbedding(
                from: pixelBuffer,
                orientation: orientation,
                screenBox: screenBox,
                visibleSensorRect: visibleSensorRect
            )
        }

        // 1. 精准人脸（带眼部关键点锚点）
        for face in cachedFaces {
            let label = face.hasPreciseEyeLandmark
                ? loc.t("人像 · 眼部", en: "Portrait · Eye", ja: "人物 · 瞳")
                : loc.t("人像", en: "Portrait", ja: "人物")
            candidates.append(
                DetectionCandidate(
                    boundingBox: face.boundingBox,
                    anchor: face.eyeAnchor,
                    label: label,
                    rawClass: "face_portrait",
                    kind: .face,
                    confidence: face.hasPreciseEyeLandmark ? 0.96 : 0.88,
                    isBackgroundFurniture: false,
                    colorSignature: signature(for: face.boundingBox),
                    visualEmbedding: neuralEmbedding(for: face.boundingBox, isBgFurniture: false)
                )
            )
        }

        // 2. 三轨 YOLO 物体（若与前景抠图高度重合，自动用更精准的像素质心替换框中心！）
        var usedForegroundIndices = Set<Int>()
        for obj in cachedYoloObjects {
            let isPerson = (obj.label == "person")
            let isAnimal = CoreMLDetector.animalClasses.contains(obj.label)

            // 如果人像已有对应脸部框包裹在其内部，避免重复把整个人体框抢走眼部锚点
            if isPerson, cachedFaces.contains(where: { obj.boundingBox.insetBy(dx: -0.04, dy: -0.04).intersects($0.boundingBox) }) {
                continue
            }

            var anchor: CGPoint
            if isPerson {
                anchor = CGPoint(x: obj.boundingBox.midX, y: obj.boundingBox.minY + obj.boundingBox.height * 0.24)
            } else if isAnimal {
                anchor = CGPoint(x: obj.boundingBox.midX, y: obj.boundingBox.minY + obj.boundingBox.height * 0.34)
            } else {
                anchor = obj.center
            }

            // 用前景抠图实例增强非人像物体的视觉重心
            if !isPerson, !obj.isBackgroundFurniture {
                if let (fgIdx, fg) = cachedForegroundSubjects.enumerated().first(where: { Self.iou($0.element.boundingBox, obj.boundingBox) > 0.42 }) {
                    usedForegroundIndices.insert(fgIdx)
                    anchor = fg.maskCentroid
                }
            }

            let kind: TrackedSubjectKind = isPerson ? .human : (isAnimal ? .animal : .yoloObject)
            candidates.append(
                DetectionCandidate(
                    boundingBox: obj.boundingBox,
                    anchor: anchor,
                    label: obj.zhLabel,
                    rawClass: obj.label,
                    kind: kind,
                    confidence: obj.confidence,
                    isBackgroundFurniture: obj.isBackgroundFurniture,
                    colorSignature: signature(for: obj.boundingBox),
                    visualEmbedding: neuralEmbedding(for: obj.boundingBox, isBgFurniture: obj.isBackgroundFurniture)
                )
            )
        }

        // 3. 未被 YOLO 覆盖的任意前景物体（花卉、建筑雕塑、手表、美食甜品、首饰等非 COCO 物体！）
        for (idx, fg) in cachedForegroundSubjects.enumerated() where !usedForegroundIndices.contains(idx) {
            if cachedFaces.contains(where: { Self.iou($0.boundingBox, fg.boundingBox) > 0.35 }) {
                continue
            }
            candidates.append(
                DetectionCandidate(
                    boundingBox: fg.boundingBox,
                    anchor: fg.maskCentroid,
                    label: fg.label,
                    rawClass: "foreground_subject",
                    kind: .foregroundSubject,
                    confidence: 0.78,
                    isBackgroundFurniture: false,
                    colorSignature: signature(for: fg.boundingBox),
                    visualEmbedding: neuralEmbedding(for: fg.boundingBox, isBgFurniture: false)
                )
            )
        }

        return candidates
    }

    private func runLowTier(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        visibleVisionROI: CGRect,
        primaryScreenBox: CGRect?,
        segmenterTrack: AIModelTrack
    ) {
        if deepLabSegmenter.isLoaded {
            cachedSegmentation = deepLabSegmenter.segment(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleVisionROI: visibleVisionROI,
                preferredTrack: segmenterTrack
            )
        }

        let classifyRequest = VNClassifyImageRequest()
        classifyRequest.regionOfInterest = visibleVisionROI

        let horizonRequest = VNDetectHorizonRequest()
        horizonRequest.regionOfInterest = visibleVisionROI

        let rectRequest = VNDetectRectanglesRequest()
        rectRequest.regionOfInterest = visibleVisionROI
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
                .map { Self.sensorToScreenRect(Self.visionToUIKitRect($0.boundingBox), visibleSensorRect: visibleSensorRect) }
                .filter {
                    let a = Self.area($0)
                    return a >= 0.14 && a <= 0.88
                }
                .sorted { Self.area($0) > Self.area($1) }
        }

        cachedObjectRects = cachedYoloObjects.map(\.boundingBox)
        let primarySensorRect = primaryScreenBox.map { Self.screenToSensorRect($0, visibleSensorRect: visibleSensorRect) }
        let secondarySensorRects = cachedObjectRects.map { Self.screenToSensorRect($0, visibleSensorRect: visibleSensorRect) }
        cachedLighting = lightAnalyzer.analyze(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            primarySubjectRect: primarySensorRect,
            secondaryObjectRects: secondarySensorRects
        )
    }

    // MARK: - 精确眼部锚点与坐标系转换工具

    private static func extractScreenEyeAnchor(
        observation: VNFaceObservation,
        sensorFaceRect: CGRect,
        screenFaceRect: CGRect,
        visibleSensorRect: CGRect
    ) -> (point: CGPoint, isPrecise: Bool) {
        let fallback = CGPoint(
            x: screenFaceRect.midX,
            y: screenFaceRect.minY + screenFaceRect.height * 0.40
        )
        guard let landmarks = observation.landmarks else {
            return (fallback, false)
        }

        func regionCenterInSensor(_ region: VNFaceLandmarkRegion2D?) -> CGPoint? {
            guard let pts = region?.normalizedPoints, !pts.isEmpty else { return nil }
            var sumX: CGFloat = 0
            var sumY: CGFloat = 0
            for p in pts {
                sumX += p.x
                sumY += p.y
            }
            let avgX = sumX / CGFloat(pts.count)
            let avgY = sumY / CGFloat(pts.count)
            // Landmark normalizedPoints 在人脸框内部，左下角原点 -> 转为传感器 UIKit 左上角坐标
            let sensorX = sensorFaceRect.minX + avgX * sensorFaceRect.width
            let sensorY = sensorFaceRect.minY + (1.0 - avgY) * sensorFaceRect.height
            return CGPoint(x: sensorX, y: sensorY)
        }

        let leftCenter = regionCenterInSensor(landmarks.leftPupil ?? landmarks.leftEye)
        let rightCenter = regionCenterInSensor(landmarks.rightPupil ?? landmarks.rightEye)

        let sensorEye: CGPoint?
        if let l = leftCenter, let r = rightCenter {
            sensorEye = CGPoint(x: (l.x + r.x) * 0.5, y: (l.y + r.y) * 0.5)
        } else {
            sensorEye = leftCenter ?? rightCenter
        }

        guard let eye = sensorEye else { return (fallback, false) }
        let sx = max(0, min(1, (eye.x - visibleSensorRect.minX) / max(0.05, visibleSensorRect.width)))
        let sy = max(0, min(1, (eye.y - visibleSensorRect.minY) / max(0.05, visibleSensorRect.height)))
        return (CGPoint(x: sx, y: sy), true)
    }

    private static func bestSemanticSubjectLabel(from classifications: [(identifier: String, confidence: Float)]) -> String {
        let loc = LocalizationManager.shared
        let map: [(keywords: [String], zh: String, en: String, ja: String)] = [
            (["flower", "blossom", "rose", "tulip", "sakura", "petal", "bouquet"], "花卉主体", "Flower", "花"),
            (["coffee", "espresso", "latte", "tea", "beverage", "drink", "cocktail"], "饮品主体", "Drink", "ドリンク"),
            (["dessert", "cake", "pastry", "ice_cream", "croissant", "donut"], "甜品主体", "Dessert", "スイーツ"),
            (["food", "dish", "noodle", "ramen", "sushi", "meal", "fruit", "plate"], "美食主体", "Food", "料理"),
            (["plant", "leaf", "bonsai", "cactus", "succulent", "tree"], "绿植主体", "Plant", "植物"),
            (["watch", "camera", "lens", "jewelry", "perfume", "glasses"], "精致静物", "Object", "静物"),
            (["statue", "sculpture", "monument", "temple", "pagoda", "tower"], "建筑地标", "Landmark", "建築"),
            (["cat", "dog", "bird", "animal", "wildlife"], "生灵主体", "Creature", "動物")
        ]
        for obs in classifications where obs.confidence >= 0.24 {
            let lower = obs.identifier.lowercased()
            for item in map {
                if item.keywords.contains(where: { lower.contains($0) }) {
                    return loc.t(item.zh, en: item.en, ja: item.ja)
                }
            }
        }
        return loc.t("前景主体", en: "Subject", ja: "被写体")
    }

    private static func sanitizedVisibleRect(_ rect: CGRect) -> CGRect {
        guard rect.width >= 0.15, rect.height >= 0.15,
              rect.minX >= -0.01, rect.minY >= -0.01,
              rect.maxX <= 1.01, rect.maxY <= 1.01 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let x = max(0, min(0.85, rect.minX))
        let y = max(0, min(0.85, rect.minY))
        let w = max(0.15, min(1.0 - x, rect.width))
        let h = max(0.15, min(1.0 - y, rect.height))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private static func sensorToScreenRect(_ sensorRect: CGRect, visibleSensorRect vis: CGRect) -> CGRect {
        let minX = (sensorRect.minX - vis.minX) / vis.width
        let minY = (sensorRect.minY - vis.minY) / vis.height
        let maxX = (sensorRect.maxX - vis.minX) / vis.width
        let maxY = (sensorRect.maxY - vis.minY) / vis.height
        let cx = max(0, min(1, minX))
        let cy = max(0, min(1, minY))
        let cMaxX = max(cx, min(1, maxX))
        let cMaxY = max(cy, min(1, maxY))
        return CGRect(x: cx, y: cy, width: cMaxX - cx, height: cMaxY - cy)
    }

    private static func screenToSensorRect(_ screenRect: CGRect, visibleSensorRect vis: CGRect) -> CGRect {
        let x = vis.minX + screenRect.minX * vis.width
        let y = vis.minY + screenRect.minY * vis.height
        let w = screenRect.width * vis.width
        let h = screenRect.height * vis.height
        return CGRect(
            x: max(0, min(1, x)),
            y: max(0, min(1, y)),
            width: max(0, min(1 - x, w)),
            height: max(0, min(1 - y, h))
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
