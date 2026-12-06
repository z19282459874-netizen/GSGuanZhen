import CoreGraphics
import Foundation

/// GS 观帧 v4.1 世界大师 AI 构图导演引擎
/// 重大升级：
/// 1. 全链路统一「屏幕可见归一化坐标系 + 6 大画幅裁切框（activeFrameRect）」：主体点、目标圆环、辅助线 1:1 像素对齐
/// 2. 直接承接 ByteTrack + 60Hz One-Euro/陀螺仪精准主目标，杜绝双重滤波滞后与多主体横跳
/// 3. 全部防抖门控升级为真物理时间戳（CFTimeInterval），30fps/45fps/60fps 行为完全一致
/// 4. 真正接入 DeepLabV3 地平线与天空比例，优化风光大师构图指引
final class CompositionEngine {
    private let semanticClassifier = SemanticClassifier()

    private var lastSubjectRect: CGRect?
    private var lastSubjectAnchor: CGPoint?
    private var lastSubjectLabel: String?
    private var lastSubjectScene: SceneCategory = .stillLife

    private var smoothedTargetAnchor: CGPoint?
    private var lockedRawTargetAnchor: CGPoint?
    private var lockedSpiralOrientation: SpiralOrientation?
    private var lastAnchorRuleID: String?
    private var smoothedFrameBox: CGRect?
    private var smoothedScore: Double = 60
    private var wasOptimal: Bool = false

    // 真时间戳丢帧滑行保持（0.28 秒：自动轻提示干脆消失不飘空气，手锁目标由 Tracker 持续输出）
    private var missedSubjectStartTime: CFTimeInterval? = nil
    private let maxHoldMissedDuration: CFTimeInterval = 0.28

    // 真时间戳自动美学风格与构图规则防抖（连续保持才切换，且已对齐最优态时绝不横跳）
    private var stableAutoMaster: MasterStyle = MasterPhotographyLibrary.defaultMaster
    private var pendingAutoMasterID: String? = nil
    private var pendingAutoMasterStartTime: CFTimeInterval = 0
    private var stableAutoRule: CompositionRule? = nil
    private var pendingAutoRule: CompositionRule? = nil
    private var pendingAutoRuleStartTime: CFTimeInterval = 0
    private var lastTargetUpdateTime: CFTimeInterval = 0

    private let thirdPoints: [CGPoint] = [
        CGPoint(x: 1.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 1.0 / 3.0, y: 2.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 2.0 / 3.0)
    ]

    private let portraitThirdPoints: [CGPoint] = [
        CGPoint(x: 1.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 1.0 / 3.0)
    ]

    func reset() {
        lastSubjectRect = nil
        lastSubjectAnchor = nil
        lastSubjectLabel = nil
        smoothedTargetAnchor = nil
        lockedRawTargetAnchor = nil
        lockedSpiralOrientation = nil
        lastAnchorRuleID = nil
        smoothedFrameBox = nil
        smoothedScore = 60
        wasOptimal = false
        missedSubjectStartTime = nil
        pendingAutoMasterID = nil
        pendingAutoMasterStartTime = 0
        stableAutoRule = nil
        pendingAutoRule = nil
        pendingAutoRuleStartTime = 0
        lastTargetUpdateTime = 0
        semanticClassifier.reset()
    }

    func evaluate(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        preferredRule: CompositionRule,
        masterSelection: MasterSelectionMode = .auto,
        activeFrameRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)
    ) -> CompositionFeedback {
        let now = vision.timestamp
        let safeFrame = Self.sanitizedActiveFrame(activeFrameRect)

        let hasPerson = !vision.faceRects.isEmpty || !vision.humanRects.isEmpty
            || vision.primaryTrackedSubject?.kind == .face
            || vision.primaryTrackedSubject?.kind == .human
        let hasAnimal = !vision.animalRects.isEmpty
            || vision.primaryTrackedSubject?.kind == .animal

        // 1. 精细万物语义识别（融合 VNClassifyImage + YOLO11m + DeepLabV3）
        let detectedElements = semanticClassifier.update(
            rawObservations: vision.classifications,
            hasPerson: hasPerson,
            hasDetectedAnimal: hasAnimal,
            lighting: vision.lighting,
            yoloObjects: vision.yoloObjects,
            segmentation: vision.segmentation
        )

        // 2. 场景分类 + ByteTrack 主体定位（已在屏幕可见坐标系 [0,1]×[0,1] 且已完成 60Hz One-Euro 平滑）
        let (scene, rawRect, rawAnchor, rawLabel) = detectSceneAndSubject(
            vision: vision,
            horizon: horizon,
            elements: detectedElements
        )

        // 3. 视线朝向检测（人脸 yaw 偏航角）
        let gazeDirection: GazeDirection
        if let yaw = vision.primaryFaceYaw {
            if yaw > 0.20 {
                gazeDirection = .right
            } else if yaw < -0.20 {
                gazeDirection = .left
            } else {
                gazeDirection = .none
            }
        } else {
            gazeDirection = .none
        }

        // 4. 寻找可用于「框式构图」的真实门窗/建筑外框
        let matchedFrameBox = findOuterFrameBox(frameRects: vision.frameRects, subjectRect: rawRect)
        let smoothedBox: CGRect?
        if let matchedFrameBox {
            smoothedBox = smoothBox(current: matchedFrameBox, now: now)
        } else {
            smoothedFrameBox = nil
            smoothedBox = nil
        }

        // 5. GS 全域摄影美学引擎匹配（真时间戳 0.85s 滞回防抖，融合千类场景模型 AestheticSceneNet）
        let activeMaster: MasterStyle
        let isAutoMaster: Bool
        switch masterSelection {
        case .manual(let manualMaster):
            activeMaster = manualMaster
            isAutoMaster = false
        case .auto:
            let candidate = MasterPhotographyLibrary.matchBestMaster(
                scene: scene,
                elements: detectedElements,
                gaze: gazeDirection,
                frameBox: smoothedBox,
                lighting: vision.lighting,
                isTopDown: horizon.isTopDown,
                aestheticDiagnosis: vision.aestheticDiagnosis
            )
            activeMaster = stabilizeAutoMaster(candidate: candidate, now: now)
            isAutoMaster = true
        }

        // 5b. 构图流派：优先尊重手动大师自带流派，其次尊重手动规则；自动模式启用 0.78s 规则迟滞防跳
        let appliedRule: CompositionRule
        if !isAutoMaster {
            appliedRule = activeMaster.baseRule
            stableAutoRule = appliedRule
            pendingAutoRule = nil
        } else if preferredRule != .auto {
            appliedRule = preferredRule
            stableAutoRule = appliedRule
            pendingAutoRule = nil
        } else {
            let candidateRule: CompositionRule
            if horizon.orientation.isLandscape && (scene == .landscape || scene == .architecture || scene == .night) {
                candidateRule = (activeMaster.baseRule == .goldenSpiral) ? .ruleOfThirds : activeMaster.baseRule
            } else {
                candidateRule = activeMaster.baseRule
            }
            appliedRule = stabilizeAutoRule(candidate: candidateRule, now: now)
        }

        // 6. 融合视觉地平线与陀螺仪倾角（横屏直接使用 60Hz 全方向重力解算的 0.1° 水平仪）
        let effectiveHorizon: HorizonStatus
        if !horizon.orientation.isLandscape,
           (scene == .landscape || scene == .architecture),
           !horizon.isTopDown,
           let visionAngle = vision.visionHorizonDegrees {
            let blended = visionAngle * 0.4 + horizon.rollDegrees * 0.6
            effectiveHorizon = HorizonStatus(
                rollDegrees: blended,
                isLevel: abs(blended) <= 1.8,
                isTopDown: false,
                topDownOffset: .zero,
                orientation: horizon.orientation
            )
        } else {
            effectiveHorizon = horizon
        }

        // 7. 真时间窗口丢帧保持 + 纯风光/建筑无局部主体时的评估路径
        let subjectRect: CGRect
        let subjectAnchor: CGPoint
        let subjectLabel: String?
        let effectiveScene: SceneCategory

        if let r = rawRect, let a = rawAnchor {
            missedSubjectStartTime = nil
            lastSubjectRect = r
            lastSubjectAnchor = a
            lastSubjectLabel = rawLabel
            lastSubjectScene = scene
            subjectRect = r
            subjectAnchor = a
            subjectLabel = rawLabel
            effectiveScene = scene
        } else if let heldRect = lastSubjectRect,
                  let heldAnchor = lastSubjectAnchor {
            if missedSubjectStartTime == nil {
                missedSubjectStartTime = now
            }
            if (now - (missedSubjectStartTime ?? now)) < maxHoldMissedDuration {
                subjectRect = heldRect
                subjectAnchor = heldAnchor
                subjectLabel = lastSubjectLabel
                effectiveScene = lastSubjectScene
            } else {
                lastSubjectRect = nil
                lastSubjectAnchor = nil
                lastSubjectLabel = nil
                smoothedTargetAnchor = nil
                lockedRawTargetAnchor = nil
                missedSubjectStartTime = nil
                return evaluateAmbientScene(
                    scene: scene == .scanning ? .landscape : scene,
                    appliedRule: appliedRule,
                    activeMaster: activeMaster,
                    isMasterAutoMatched: isAutoMaster,
                    framingBox: smoothedBox,
                    horizon: effectiveHorizon,
                    lighting: vision.lighting,
                    segmentation: vision.segmentation,
                    detectedElements: detectedElements,
                    aestheticDiagnosis: vision.aestheticDiagnosis,
                    now: now
                )
            }
        } else {
            return evaluateAmbientScene(
                scene: scene == .scanning ? .landscape : scene,
                appliedRule: appliedRule,
                activeMaster: activeMaster,
                isMasterAutoMatched: isAutoMaster,
                framingBox: smoothedBox,
                horizon: effectiveHorizon,
                lighting: vision.lighting,
                segmentation: vision.segmentation,
                detectedElements: detectedElements,
                aestheticDiagnosis: vision.aestheticDiagnosis,
                now: now
            )
        }

        // 8. 将屏幕空间的主体锚点投影到当前有效画幅框（如 16:9 / 1:1 / 2.39:1）内的局部坐标 [0,1]×[0,1]
        let localSubjectAnchor = CGPoint(
            x: max(0, min(1, (subjectAnchor.x - safeFrame.minX) / safeFrame.width)),
            y: max(0, min(1, (subjectAnchor.y - safeFrame.minY) / safeFrame.height))
        )

        // 9. 带滞回锁的黄金螺旋象限方向
        let rawSpiral = chooseSpiralOrientation(subjectAnchor: localSubjectAnchor, scene: effectiveScene, gaze: gazeDirection)
        let spiralOrientation = stabilizeSpiral(candidate: rawSpiral, subjectAnchor: localSubjectAnchor)

        // 10. 计算当前有效画幅内的目标构图锚点，再映回屏幕可见归一化坐标（支持横竖屏自适应语法）
        let anchorContextKey = "\(activeMaster.id)_\(appliedRule.rawValue)_\(effectiveHorizon.orientation.rawValue)_\(Int((safeFrame.height * 100).rounded()))"
        let rawLocalTarget: CGPoint
        if let customAnchor = activeMaster.preferredAnchor, appliedRule != .negativeSpace, appliedRule != .frameInFrame, !effectiveHorizon.orientation.isLandscape {
            rawLocalTarget = customAnchor
        } else {
            rawLocalTarget = computeTargetAnchor(
                rule: appliedRule,
                subjectAnchor: localSubjectAnchor,
                scene: effectiveScene,
                gaze: gazeDirection,
                spiral: spiralOrientation,
                frameBox: smoothedBox,
                activeFrameRect: safeFrame,
                orientation: effectiveHorizon.orientation
            )
        }

        let rawScreenTarget = CGPoint(
            x: safeFrame.minX + rawLocalTarget.x * safeFrame.width,
            y: safeFrame.minY + rawLocalTarget.y * safeFrame.height
        )

        let targetAnchor = stabilizeAndSmoothTargetAnchor(
            candidate: rawScreenTarget,
            subjectAnchor: subjectAnchor,
            contextKey: anchorContextKey,
            now: now
        )

        // 按有效画幅尺寸归一化误差向量，确保宽银幕与全屏的「对齐半径」视觉手感完全一致
        let normDX = (targetAnchor.x - subjectAnchor.x) / safeFrame.width
        let normDY = (targetAnchor.y - subjectAnchor.y) / safeFrame.height
        let distance = hypot(normDX, normDY)
        let alignmentVector = CGVector(dx: targetAnchor.x - subjectAnchor.x, dy: targetAnchor.y - subjectAnchor.y)

        // 11. 景别、留白与光影/杂物综合评分（100 分制）
        let frameArea = max(0.1, safeFrame.width * safeFrame.height)
        let area = (subjectRect.width * subjectRect.height) / frameArea
        let zoomSuggestion = evaluateZoom(rect: subjectRect, area: area, scene: effectiveScene, rule: appliedRule)
        let headroomWarning = evaluateHeadroom(rect: subjectRect, scene: effectiveScene, activeFrameRect: safeFrame)

        let alignmentScore = max(0.0, 48.0 * (1.0 - min(Double(distance) / 0.30, 1.0)))
        let levelScore: Double
        if effectiveHorizon.isTopDown {
            let err = hypot(Double(effectiveHorizon.topDownOffset.x), Double(effectiveHorizon.topDownOffset.y))
            levelScore = max(0.0, 22.0 * (1.0 - min(err / 0.45, 1.0)))
        } else {
            levelScore = max(0.0, 22.0 * (1.0 - min(abs(effectiveHorizon.rollDegrees) / 14.0, 1.0)))
        }

        var craftScore = 30.0
        if zoomSuggestion != .none { craftScore -= 10.0 }
        if headroomWarning != nil { craftScore -= 7.0 }
        if !vision.lighting.clutterEdges.isEmpty { craftScore -= 8.0 }
        if vision.lighting.overexposedRatio > 0.14 { craftScore -= 6.0 }

        let rawTotal = max(0.0, min(100.0, alignmentScore + levelScore + craftScore))
        let scoreStepAlpha = 0.08
        smoothedScore = smoothedScore * (1.0 - scoreStepAlpha) + rawTotal * scoreStepAlpha
        let finalScore = Int(smoothedScore.rounded())

        let isAligned = distance < 0.062
        let noBlockingIssue = zoomSuggestion == .none && vision.lighting.clutterEdges.isEmpty
        let optimalCandidate = finalScore >= 84 && isAligned && effectiveHorizon.isLevel && noBlockingIssue
        let keepOptimal = wasOptimal && finalScore >= 76 && distance < 0.088 && abs(effectiveHorizon.rollDegrees) <= 3.2
        let isOptimal = optimalCandidate || keepOptimal
        wasOptimal = isOptimal

        let semanticTip = SemanticClassifier.directorTip(
            for: detectedElements,
            rule: appliedRule,
            gaze: gazeDirection,
            isTopDown: effectiveHorizon.isTopDown,
            lighting: vision.lighting
        )
        let directorTip: String?
        if vision.portraitPose.isActive, let poseCue = vision.portraitPose.cueText {
            directorTip = poseCue
        } else {
            directorTip = activeMaster.shootingTip.isEmpty ? semanticTip : activeMaster.shootingTip
        }

        let (primaryHint, secondaryHint) = buildHints(
            scene: effectiveScene,
            appliedRule: appliedRule,
            activeMaster: activeMaster,
            dx: normDX,
            dy: normDY,
            distance: distance,
            zoomSuggestion: zoomSuggestion,
            headroomWarning: headroomWarning,
            directorTip: directorTip,
            horizon: effectiveHorizon,
            lighting: vision.lighting,
            isOptimal: isOptimal
        )

        return CompositionFeedback(
            scene: effectiveScene,
            appliedRule: appliedRule,
            activeMaster: activeMaster,
            isMasterAutoMatched: isAutoMaster,
            score: finalScore,
            isOptimal: isOptimal,
            detectedElements: detectedElements,
            subjectRect: subjectRect,
            subjectAnchor: subjectAnchor,
            targetAnchor: targetAnchor,
            framingBox: smoothedBox,
            spiralOrientation: spiralOrientation,
            gazeDirection: gazeDirection,
            alignmentVector: alignmentVector,
            zoomSuggestion: zoomSuggestion,
            horizon: effectiveHorizon,
            lighting: vision.lighting,
            portraitPose: vision.portraitPose,
            isTargetLocked: vision.lockedObjectLabel != nil,
            lockedTargetLabel: vision.lockedObjectLabel,
            subjectLabel: subjectLabel,
            primaryHint: primaryHint,
            secondaryHint: secondaryHint,
            aestheticDiagnosis: vision.aestheticDiagnosis
        )
    }

    /// 真时间戳防抖：连续 1.05 秒稳定命中同一新美学配置才切换，且已进入黄金构图最优态时牢牢锁住不闪跳
    private func stabilizeAutoMaster(candidate: MasterStyle, now: CFTimeInterval) -> MasterStyle {
        if candidate.id == stableAutoMaster.id {
            pendingAutoMasterID = nil
            pendingAutoMasterStartTime = 0
            return stableAutoMaster
        }
        if wasOptimal {
            return stableAutoMaster
        }
        if pendingAutoMasterID == candidate.id {
            if (now - pendingAutoMasterStartTime) >= 1.05 {
                stableAutoMaster = candidate
                pendingAutoMasterID = nil
                pendingAutoMasterStartTime = 0
            }
        } else {
            pendingAutoMasterID = candidate.id
            pendingAutoMasterStartTime = now
        }
        return stableAutoMaster
    }

    /// 自动构图规则 0.78s 防抖迟滞（彻底消除临界区“螺旋↔三分”来回闪烁）
    private func stabilizeAutoRule(candidate: CompositionRule, now: CFTimeInterval) -> CompositionRule {
        guard let current = stableAutoRule else {
            stableAutoRule = candidate
            return candidate
        }
        if candidate == current {
            pendingAutoRule = nil
            pendingAutoRuleStartTime = 0
            return current
        }
        if wasOptimal {
            return current
        }
        if pendingAutoRule == candidate {
            if (now - pendingAutoRuleStartTime) >= 0.78 {
                stableAutoRule = candidate
                pendingAutoRule = nil
                pendingAutoRuleStartTime = 0
            }
        } else {
            pendingAutoRule = candidate
            pendingAutoRuleStartTime = now
        }
        return stableAutoRule ?? candidate
    }

    // MARK: - 场景与主体定位（直接承接 ByteTrack 持久化主目标）

    private func detectSceneAndSubject(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        elements: [SemanticTag]
    ) -> (SceneCategory, CGRect?, CGPoint?, String?) {
        let groups = Set(elements.map(\.group))
        let ids = Set(elements.map(\.id))
        let hasUrban = groups.contains(.urban)
        let hasLandscape = groups.contains(.mountain) || groups.contains(.water) || groups.contains(.sky) || groups.contains(.cloudFog)
        let hasCloseup = groups.contains(.food) || ids.contains("flower") || ids.contains("sakura") || groups.contains(.object)

        // 优先使用经 ByteTrack 确认与 60Hz One-Euro 滤波后的主目标（含用户手锁、人眼、动物、YOLO 物体、iOS 17+ 前景抠图）
        if let tracked = vision.primaryTrackedSubject, tracked.isConfirmed {
            if tracked.isUserLocked {
                let scene: SceneCategory
                switch tracked.kind {
                case .face, .human: scene = .portrait
                case .animal: scene = .pet
                default: scene = horizon.isTopDown ? .topDown : .stillLife
                }
                return (scene, tracked.boundingBox, tracked.anchor, tracked.label)
            }

            switch tracked.kind {
            case .face, .human:
                return (.portrait, tracked.boundingBox, tracked.anchor, tracked.label)

            case .animal:
                return (.pet, tracked.boundingBox, tracked.anchor, tracked.label)

            case .yoloObject, .manualBox:
                if horizon.isTopDown {
                    return (.topDown, tracked.boundingBox, tracked.anchor, tracked.label)
                }
                if ids.contains("night") || ids.contains("neon") || vision.lighting.averageLuma < 0.16 {
                    return (.night, tracked.boundingBox, tracked.anchor, tracked.label)
                }
                return (.stillLife, tracked.boundingBox, tracked.anchor, tracked.label)

            case .foregroundSubject:
                let area = tracked.boundingBox.width * tracked.boundingBox.height
                // 大场面纯风光/城市建筑且前景框过大时，走风光地平线引导而不乱画框
                if (hasLandscape || hasUrban) && !hasCloseup && area > 0.56 {
                    return (hasUrban ? .architecture : .landscape, nil, nil, nil)
                }
                if horizon.isTopDown {
                    return (.topDown, tracked.boundingBox, tracked.anchor, tracked.label)
                }
                let category: SceneCategory
                if hasCloseup { category = .stillLife }
                else if hasUrban { category = .architecture }
                else if hasLandscape { category = .landscape }
                else { category = .stillLife }
                return (category, tracked.boundingBox, tracked.anchor, tracked.label)
            }
        }

        // 无局部主体时的环境场景判断
        if horizon.isTopDown { return (.topDown, nil, nil, nil) }
        if ids.contains("night") || ids.contains("neon") || ids.contains("starry") || vision.lighting.averageLuma < 0.16 {
            return (.night, nil, nil, nil)
        }
        return (hasUrban ? .architecture : .landscape, nil, nil, nil)
    }

    // MARK: - 目标构图锚点计算（位于当前有效画幅局部空间 [0, 1]×[0, 1]）

    private func chooseSpiralOrientation(
        subjectAnchor: CGPoint,
        scene: SceneCategory,
        gaze: GazeDirection
    ) -> SpiralOrientation {
        if gaze == .right { return .topLeft }
        if gaze == .left { return .topRight }
        let isRight = subjectAnchor.x >= 0.5
        if scene == .portrait || scene == .pet {
            return isRight ? .topRight : .topLeft
        }
        let isBottom = subjectAnchor.y > 0.55
        switch (isRight, isBottom) {
        case (true, false): return .topRight
        case (false, false): return .topLeft
        case (true, true): return .bottomRight
        case (false, true): return .bottomLeft
        }
    }

    private func computeTargetAnchor(
        rule: CompositionRule,
        subjectAnchor: CGPoint,
        scene: SceneCategory,
        gaze: GazeDirection,
        spiral: SpiralOrientation,
        frameBox: CGRect?,
        activeFrameRect: CGRect,
        orientation: CaptureOrientation = .portrait
    ) -> CGPoint {
        switch rule {
        case .goldenSpiral, .auto:
            return spiral.focalPoint

        case .negativeSpace:
            if orientation == .landscapeLeft {
                let x: CGFloat = (scene == .portrait || scene == .pet) ? 0.36 : 0.50
                return subjectAnchor.y < 0.5 ? CGPoint(x: x, y: 0.28) : CGPoint(x: x, y: 0.72)
            } else if orientation == .landscapeRight {
                let x: CGFloat = (scene == .portrait || scene == .pet) ? 0.64 : 0.50
                return subjectAnchor.y < 0.5 ? CGPoint(x: x, y: 0.28) : CGPoint(x: x, y: 0.72)
            }
            let y: CGFloat = (scene == .portrait || scene == .pet) ? 0.38 : 0.52
            switch gaze {
            case .right:
                return CGPoint(x: 0.30, y: y)
            case .left:
                return CGPoint(x: 0.70, y: y)
            case .none:
                return subjectAnchor.x < 0.5 ? CGPoint(x: 0.28, y: y) : CGPoint(x: 0.72, y: y)
            }

        case .frameInFrame:
            if let box = frameBox {
                let lx = max(0.15, min(0.85, (box.midX - activeFrameRect.minX) / activeFrameRect.width))
                let ly = max(0.15, min(0.85, (box.midY - activeFrameRect.minY) / activeFrameRect.height))
                return CGPoint(x: lx, y: ly)
            }
            return CGPoint(x: 0.5, y: 0.5)

        case .diagonal:
            let diagonalAnchors: [CGPoint] = [
                CGPoint(x: 0.33, y: 0.33),
                CGPoint(x: 0.67, y: 0.67),
                CGPoint(x: 0.67, y: 0.33),
                CGPoint(x: 0.33, y: 0.67)
            ]
            return diagonalAnchors.min {
                hypot($0.x - subjectAnchor.x, $0.y - subjectAnchor.y) <
                hypot($1.x - subjectAnchor.x, $1.y - subjectAnchor.y)
            } ?? CGPoint(x: 0.33, y: 0.33)

        case .symmetry:
            if orientation == .landscapeLeft {
                return CGPoint(x: (scene == .portrait) ? 0.42 : 0.5, y: 0.5)
            } else if orientation == .landscapeRight {
                return CGPoint(x: (scene == .portrait) ? 0.58 : 0.5, y: 0.5)
            }
            return CGPoint(x: 0.5, y: (scene == .portrait) ? 0.42 : 0.5)

        case .leadingLines:
            if orientation == .landscapeLeft {
                return CGPoint(x: 0.382, y: 0.5)
            } else if orientation == .landscapeRight {
                return CGPoint(x: 0.618, y: 0.5)
            }
            return CGPoint(x: 0.5, y: 0.382)

        case .ruleOfThirds:
            let candidates: [CGPoint]
            if scene == .portrait || scene == .pet {
                switch orientation {
                case .landscapeLeft:
                    candidates = [CGPoint(x: 1.0 / 3.0, y: 1.0 / 3.0), CGPoint(x: 1.0 / 3.0, y: 2.0 / 3.0)]
                case .landscapeRight:
                    candidates = [CGPoint(x: 2.0 / 3.0, y: 1.0 / 3.0), CGPoint(x: 2.0 / 3.0, y: 2.0 / 3.0)]
                default:
                    candidates = portraitThirdPoints
                }
            } else {
                candidates = thirdPoints
            }
            return candidates.min {
                hypot($0.x - subjectAnchor.x, $0.y - subjectAnchor.y) <
                hypot($1.x - subjectAnchor.x, $1.y - subjectAnchor.y)
            } ?? CGPoint(x: 0.5, y: 0.5)
        }
    }

    private func findOuterFrameBox(frameRects: [CGRect], subjectRect: CGRect?) -> CGRect? {
        guard !frameRects.isEmpty else { return nil }
        if let subject = subjectRect {
            if let enclosing = frameRects.first(where: { box in
                box.width > subject.width * 1.15 &&
                box.height > subject.height * 1.15 &&
                box.intersects(subject)
            }) {
                return enclosing
            }
        }
        return frameRects.first
    }

    // MARK: - 景别、留白与提示生成

    private func evaluateZoom(
        rect: CGRect,
        area: CGFloat,
        scene: SceneCategory,
        rule: CompositionRule
    ) -> ZoomSuggestion {
        if rule == .negativeSpace {
            if area < 0.020 { return .zoomIn }
            if area > 0.55 { return .zoomOut }
            return .none
        }
        switch scene {
        case .portrait, .pet:
            if area < 0.032 { return .zoomIn }
            if area > 0.74 { return .zoomOut }
        case .stillLife, .topDown:
            if area < 0.035 { return .zoomIn }
            if area > 0.70 { return .zoomOut }
        case .landscape, .architecture, .night, .scanning:
            break
        }
        return .none
    }

    private func evaluateHeadroom(rect: CGRect, scene: SceneCategory, activeFrameRect: CGRect) -> String? {
        guard scene == .portrait else { return nil }
        let localMinY = (rect.minY - activeFrameRect.minY) / activeFrameRect.height
        if localMinY < 0.04 { return "头顶偏挤，镜头略微上抬" }
        if localMinY > 0.45 { return "头顶留白过多，镜头稍微下压" }
        return nil
    }

    private func evaluateAmbientScene(
        scene: SceneCategory,
        appliedRule: CompositionRule,
        activeMaster: MasterStyle,
        isMasterAutoMatched: Bool,
        framingBox: CGRect?,
        horizon: HorizonStatus,
        lighting: LightingDiagnosis,
        segmentation: SemanticSegmentationSummary,
        detectedElements: [SemanticTag],
        aestheticDiagnosis: AestheticSceneDiagnosis,
        now: CFTimeInterval
    ) -> CompositionFeedback {
        let angleAbs = abs(horizon.rollDegrees)
        var rawScore: Double
        if horizon.isTopDown {
            let err = hypot(Double(horizon.topDownOffset.x), Double(horizon.topDownOffset.y))
            rawScore = max(35.0, min(96.0, 96.0 - err * 120.0))
        } else {
            rawScore = max(35.0, min(95.0, 95.0 - angleAbs * 4.2))
        }
        if !lighting.clutterEdges.isEmpty { rawScore -= 8.0 }
        if lighting.overexposedRatio > 0.14 { rawScore -= 6.0 }

        // DeepLabV3 像素级天空/地平线构图加分与提示
        var horizonPlacementHint: String? = nil
        if let estY = segmentation.estimatedHorizonY, segmentation.skyRatio > 0.18, !horizon.isTopDown {
            let targetY: CGFloat
            switch activeMaster.overlayGeometry {
            case .horizonSplit(let ratio, _, _): targetY = ratio
            default: targetY = (segmentation.skyRatio > 0.5) ? 0.66 : 0.34
            }
            let diff = estY - targetY
            if abs(diff) > 0.14 {
                rawScore -= 6.0
                horizonPlacementHint = diff > 0 ? "地平线偏低，镜头略微下压对齐黄金分割" : "地平线偏高，镜头略微上扬留出天空"
            }
        }

        smoothedScore = smoothedScore * 0.90 + rawScore * 0.10
        let finalScore = Int(smoothedScore.rounded())
        let isOptimal = horizon.isLevel && finalScore >= 85 && lighting.clutterEdges.isEmpty
        wasOptimal = isOptimal

        let tip = activeMaster.shootingTip

        let primaryHint: String
        let secondaryHint: String?

        if horizon.isTopDown {
            primaryHint = horizon.isLevel ? "俯拍已水平，\(activeMaster.name)构图极佳" : "对齐中央双十字保持桌面平行"
            secondaryHint = tip
        } else if !horizon.isLevel {
            let dir = horizon.rollDegrees > 0 ? "向左微旋" : "向右微旋"
            primaryHint = "\(dir)校正地平线 (\(Int(angleAbs.rounded()))°)"
            secondaryHint = tip
        } else if let hpHint = horizonPlacementHint {
            primaryHint = hpHint
            secondaryHint = tip
        } else if let edge = lighting.clutterEdges.first {
            primaryHint = "\(edge.rawValue)边缘有杂物入镜，微转避开"
            secondaryHint = tip
        } else {
            primaryHint = "\(activeMaster.name)构图已就绪，地平线稳健"
            secondaryHint = tip
        }

        return CompositionFeedback(
            scene: scene,
            appliedRule: appliedRule,
            activeMaster: activeMaster,
            isMasterAutoMatched: isMasterAutoMatched,
            score: finalScore,
            isOptimal: isOptimal,
            detectedElements: detectedElements,
            subjectRect: nil,
            subjectAnchor: nil,
            targetAnchor: nil,
            framingBox: framingBox,
            spiralOrientation: .topRight,
            gazeDirection: .none,
            alignmentVector: .zero,
            zoomSuggestion: .none,
            horizon: horizon,
            lighting: lighting,
            portraitPose: .inactive,
            isTargetLocked: false,
            lockedTargetLabel: nil,
            subjectLabel: nil,
            primaryHint: primaryHint,
            secondaryHint: secondaryHint,
            aestheticDiagnosis: aestheticDiagnosis
        )
    }

    private func buildHints(
        scene: SceneCategory,
        appliedRule: CompositionRule,
        activeMaster: MasterStyle,
        dx: CGFloat,
        dy: CGFloat,
        distance: CGFloat,
        zoomSuggestion: ZoomSuggestion,
        headroomWarning: String?,
        directorTip: String?,
        horizon: HorizonStatus,
        lighting: LightingDiagnosis,
        isOptimal: Bool
    ) -> (String, String?) {
        if isOptimal {
            return ("\(activeMaster.name)构图极佳，稳住拍摄", directorTip)
        }

        var secondary: String? = directorTip
        if !horizon.isLevel {
            if horizon.isTopDown {
                secondary = "对齐中央双十字保持俯拍水平"
            } else {
                let deg = Int(abs(horizon.rollDegrees).rounded())
                let dir = horizon.rollDegrees > 0 ? "向左微调水平" : "向右微调水平"
                secondary = "\(dir) \(deg)°"
            }
        } else if let headroomWarning {
            secondary = headroomWarning
        }

        if !horizon.isTopDown && abs(horizon.rollDegrees) > 6.0 {
            let deg = Int(abs(horizon.rollDegrees).rounded())
            let dir = horizon.rollDegrees > 0 ? "向左旋转" : "向右旋转"
            return ("\(dir)机身校正水平 (\(deg)°)", secondary)
        }

        if let clutter = lighting.clutterEdges.first, distance < 0.09 {
            return ("\(clutter.rawValue)边缘有杂物穿帮，略转避开", secondary)
        }

        let threshold: CGFloat = 0.052
        if distance >= threshold {
            let horizontalDir: String? = dx > threshold ? "左移" : (dx < -threshold ? "右移" : nil)
            let verticalDir: String? = dy > threshold ? "上抬" : (dy < -threshold ? "下压" : nil)
            let anchorName: String
            switch appliedRule {
            case .goldenSpiral, .auto: anchorName = "螺旋焦点"
            case .negativeSpace: anchorName = "留白构图点"
            case .frameInFrame: anchorName = "画框中心"
            case .diagonal: anchorName = "对角交点"
            case .symmetry: anchorName = "对称中轴"
            case .leadingLines: anchorName = "透视汇聚点"
            case .ruleOfThirds: anchorName = "三分点"
            }

            switch (horizontalDir, verticalDir) {
            case let (h?, v?):
                return ("镜头\(h)并\(v)，对准\(anchorName)", secondary)
            case let (h?, nil):
                return ("镜头稍微\(h)，对准\(anchorName)", secondary)
            case let (nil, v?):
                return ("镜头稍微\(v)，对准\(anchorName)", secondary)
            case (nil, nil):
                break
            }
        }

        if let zoomLabel = zoomSuggestion.label {
            return ("位置已准，建议\(zoomLabel)", secondary)
        }

        return ("微调稳住\(appliedRule.rawValue)构图", secondary)
    }

    // MARK: - 滞回防跳与时间无关指数平滑

    private func stabilizeSpiral(candidate: SpiralOrientation, subjectAnchor: CGPoint) -> SpiralOrientation {
        guard let locked = lockedSpiralOrientation else {
            lockedSpiralOrientation = candidate
            return candidate
        }
        if locked == candidate { return locked }
        let distLocked = hypot(locked.focalPoint.x - subjectAnchor.x, locked.focalPoint.y - subjectAnchor.y)
        let distCandidate = hypot(candidate.focalPoint.x - subjectAnchor.x, candidate.focalPoint.y - subjectAnchor.y)
        if distCandidate + 0.11 < distLocked {
            lockedSpiralOrientation = candidate
            return candidate
        }
        return locked
    }

    private func stabilizeAndSmoothTargetAnchor(
        candidate: CGPoint,
        subjectAnchor: CGPoint,
        contextKey: String,
        now: CFTimeInterval
    ) -> CGPoint {
        if lastAnchorRuleID != contextKey {
            lastAnchorRuleID = contextKey
            lockedRawTargetAnchor = candidate
        } else if let locked = lockedRawTargetAnchor {
            // 黄金对齐锁定态下绝不跳换目标锚点，防止按下快门瞬间指引环突然逃走
            if !wasOptimal {
                let lockedDistToSubj = hypot(locked.x - subjectAnchor.x, locked.y - subjectAnchor.y)
                let candDistToSubj = hypot(candidate.x - subjectAnchor.x, candidate.y - subjectAnchor.y)
                let moveBetweenTargets = hypot(candidate.x - locked.x, candidate.y - locked.y)
                // 当用户正在逼近当前锚点（距目标 < 0.22）时提高换点门槛至 0.14，手感极度跟手稳定
                let switchMargin: CGFloat = (lockedDistToSubj < 0.22) ? 0.14 : 0.10
                if moveBetweenTargets < 0.08 || (candDistToSubj + switchMargin < lockedDistToSubj) {
                    lockedRawTargetAnchor = candidate
                }
            }
        } else {
            lockedRawTargetAnchor = candidate
        }

        let goal = lockedRawTargetAnchor ?? candidate
        guard let prev = smoothedTargetAnchor else {
            smoothedTargetAnchor = goal
            lastTargetUpdateTime = now
            return goal
        }
        let dt = lastTargetUpdateTime > 0 ? max(0.005, min(0.1, now - lastTargetUpdateTime)) : 0.016
        lastTargetUpdateTime = now

        let d = hypot(goal.x - prev.x, goal.y - prev.y)
        if d < 0.0025 { return prev }
        // 帧率无关指数平滑（τ = 0.09s）
        let alpha = CGFloat(1.0 - exp(-dt / 0.09))
        let next = CGPoint(
            x: prev.x + (goal.x - prev.x) * alpha,
            y: prev.y + (goal.y - prev.y) * alpha
        )
        smoothedTargetAnchor = next
        return next
    }

    private func smoothBox(current: CGRect, now: CFTimeInterval) -> CGRect {
        guard let prev = smoothedFrameBox else {
            smoothedFrameBox = current
            return current
        }
        let a: CGFloat = 0.14
        let next = CGRect(
            x: prev.origin.x + (current.origin.x - prev.origin.x) * a,
            y: prev.origin.y + (current.origin.y - prev.origin.y) * a,
            width: prev.size.width + (current.size.width - prev.size.width) * a,
            height: prev.size.height + (current.size.height - prev.size.height) * a
        )
        smoothedFrameBox = next
        return next
    }

    private static func sanitizedActiveFrame(_ rect: CGRect) -> CGRect {
        guard rect.width >= 0.15, rect.height >= 0.15 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        return rect
    }
}
