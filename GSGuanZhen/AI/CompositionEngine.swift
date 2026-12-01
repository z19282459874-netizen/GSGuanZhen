import CoreGraphics
import Foundation

/// GS 观帧 3.0 世界大师 AI 构图导演引擎
/// 支持 24 位世界摄影大师流派自适应匹配、7 大当代构图与专属大师几何骨架、视线留白、画中画框式检测、光影与杂物穿帮扣分提醒
final class CompositionEngine {
    private let semanticClassifier = SemanticClassifier()

    private var smoothedSubjectRect: CGRect?
    private var smoothedSubjectAnchor: CGPoint?
    private var smoothedTargetAnchor: CGPoint?
    private var lockedRawTargetAnchor: CGPoint?
    private var lockedSpiralOrientation: SpiralOrientation?
    private var lastAnchorRuleID: String?
    private var smoothedFrameBox: CGRect?
    private var smoothedScore: Double = 60
    private var wasOptimal: Bool = false

    // 丢帧保持 + 离群瞬移拦截（杜绝指示点乱跳和闪烁）
    private var missedSubjectFrames: Int = 0
    private let maxHoldMissedFrames: Int = 6
    private var pendingOutlierAnchor: CGPoint?
    private var pendingOutlierHits: Int = 0

    // 自动大师匹配防抖，防止画面轻微晃动导致大师流派频繁跳变
    private var stableAutoMaster: MasterStyle = MasterPhotographyLibrary.defaultMaster
    private var pendingAutoMasterID: String?
    private var pendingAutoMasterHits: Int = 0

    private let scoreAlpha: Double = 0.18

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
        smoothedSubjectRect = nil
        smoothedSubjectAnchor = nil
        smoothedTargetAnchor = nil
        lockedRawTargetAnchor = nil
        lockedSpiralOrientation = nil
        lastAnchorRuleID = nil
        smoothedFrameBox = nil
        smoothedScore = 60
        wasOptimal = false
        missedSubjectFrames = 0
        pendingOutlierAnchor = nil
        pendingOutlierHits = 0
        pendingAutoMasterID = nil
        pendingAutoMasterHits = 0
        semanticClassifier.reset()
    }

    func evaluate(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        preferredRule: CompositionRule,
        masterSelection: MasterSelectionMode = .auto
    ) -> CompositionFeedback {
        let hasPerson = !vision.faceRects.isEmpty || !vision.humanRects.isEmpty
        let hasAnimal = !vision.animalRects.isEmpty

        // 1. 精细万物语义识别（150+ 摄影词库）
        let detectedElements = semanticClassifier.update(
            rawObservations: vision.classifications,
            hasPerson: hasPerson,
            hasDetectedAnimal: hasAnimal,
            lighting: vision.lighting
        )

        // 2. 场景分类 + 主体定位
        let (scene, rawRect, rawAnchor) = detectSceneAndSubject(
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
            smoothedBox = smoothBox(current: matchedFrameBox)
        } else {
            smoothedFrameBox = nil
            smoothedBox = nil
        }

        // 5. 世界摄影大师匹配（AI 自动导演匹配 或 锁定用户手选大师）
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
                isTopDown: horizon.isTopDown
            )
            activeMaster = stabilizeAutoMaster(candidate: candidate)
            isAutoMaster = true
        }

        // 5b. 构图流派：优先尊重手动大师自带流派，其次尊重手动规则
        let appliedRule: CompositionRule
        if !isAutoMaster {
            appliedRule = activeMaster.baseRule
        } else if preferredRule != .auto {
            appliedRule = preferredRule
        } else {
            appliedRule = activeMaster.baseRule
        }

        // 6. 融合视觉地平线与陀螺仪倾角
        let effectiveHorizon: HorizonStatus
        if (scene == .landscape || scene == .architecture), !horizon.isTopDown, let visionAngle = vision.visionHorizonDegrees {
            let blended = visionAngle * 0.4 + horizon.rollDegrees * 0.6
            effectiveHorizon = HorizonStatus(
                rollDegrees: blended,
                isLevel: abs(blended) <= 2.2,
                isTopDown: false,
                topDownOffset: .zero
            )
        } else {
            effectiveHorizon = horizon
        }

        // 7. 丢帧保持 + 纯风光/建筑无局部主体时的评估路径
        let effectiveRawRect: CGRect
        let effectiveRawAnchor: CGPoint
        if let rawRect, let rawAnchor {
            missedSubjectFrames = 0
            effectiveRawRect = rawRect
            effectiveRawAnchor = rawAnchor
        } else if let heldRect = smoothedSubjectRect,
                  let heldAnchor = smoothedSubjectAnchor,
                  missedSubjectFrames < maxHoldMissedFrames {
            // 偶发丢检时保持上一帧平滑主体，杜绝指示点闪烁消失
            missedSubjectFrames += 1
            effectiveRawRect = heldRect
            effectiveRawAnchor = heldAnchor
        } else {
            smoothedSubjectRect = nil
            smoothedSubjectAnchor = nil
            smoothedTargetAnchor = nil
            lockedRawTargetAnchor = nil
            pendingOutlierAnchor = nil
            pendingOutlierHits = 0
            return evaluateAmbientScene(
                scene: scene == .scanning ? .landscape : scene,
                appliedRule: appliedRule,
                activeMaster: activeMaster,
                isMasterAutoMatched: isAutoMaster,
                framingBox: smoothedBox,
                horizon: effectiveHorizon,
                lighting: vision.lighting,
                detectedElements: detectedElements
            )
        }

        // 8. 离群瞬移拦截 + 自适应阻尼平滑主体边界框与参考锚点
        let isLockedByUser = (vision.lockedObjectLabel != nil)
        let (subjectRect, subjectAnchor) = updateStableSubject(
            rawRect: effectiveRawRect,
            rawAnchor: effectiveRawAnchor,
            isLockedByUser: isLockedByUser
        )

        // 9. 带滞回锁的黄金螺旋象限方向（防止中线附近左右横跳）
        let rawSpiral = chooseSpiralOrientation(subjectAnchor: subjectAnchor, scene: scene, gaze: gazeDirection)
        let spiralOrientation = stabilizeSpiral(candidate: rawSpiral, subjectAnchor: subjectAnchor)

        // 10. 计算当前流派/大师的目标构图锚点，并施加滞回锁定与平滑插值
        let anchorContextKey = "\(activeMaster.id)_\(appliedRule.rawValue)"
        let rawTargetAnchor: CGPoint
        if let customAnchor = activeMaster.preferredAnchor, appliedRule != .negativeSpace, appliedRule != .frameInFrame {
            rawTargetAnchor = customAnchor
        } else {
            rawTargetAnchor = computeTargetAnchor(
                rule: appliedRule,
                subjectAnchor: subjectAnchor,
                scene: scene,
                gaze: gazeDirection,
                spiral: spiralOrientation,
                frameBox: smoothedBox
            )
        }
        let targetAnchor = stabilizeAndSmoothTargetAnchor(
            candidate: rawTargetAnchor,
            subjectAnchor: subjectAnchor,
            contextKey: anchorContextKey
        )

        let dx = targetAnchor.x - subjectAnchor.x
        let dy = targetAnchor.y - subjectAnchor.y
        let distance = hypot(dx, dy)
        let alignmentVector = CGVector(dx: dx, dy: dy)

        // 11. 景别、留白与光影/杂物综合评分（100 分制）
        let area = subjectRect.width * subjectRect.height
        let zoomSuggestion = evaluateZoom(rect: subjectRect, area: area, scene: scene, rule: appliedRule)
        let headroomWarning = evaluateHeadroom(rect: subjectRect, scene: scene)

        let alignmentScore = max(0.0, 46.0 * (1.0 - min(Double(distance) / 0.30, 1.0)))
        let levelScore: Double
        if effectiveHorizon.isTopDown {
            let err = hypot(Double(effectiveHorizon.topDownOffset.x), Double(effectiveHorizon.topDownOffset.y))
            levelScore = max(0.0, 22.0 * (1.0 - min(err / 0.45, 1.0)))
        } else {
            levelScore = max(0.0, 22.0 * (1.0 - min(abs(effectiveHorizon.rollDegrees) / 14.0, 1.0)))
        }

        var craftScore = 32.0
        if zoomSuggestion != .none { craftScore -= 10.0 }
        if headroomWarning != nil { craftScore -= 7.0 }
        if !vision.lighting.clutterEdges.isEmpty { craftScore -= 8.0 }
        if vision.lighting.overexposedRatio > 0.14 { craftScore -= 6.0 }

        let rawTotal = max(0.0, min(100.0, alignmentScore + levelScore + craftScore))
        smoothedScore = smoothedScore * (1.0 - scoreAlpha) + rawTotal * scoreAlpha
        let finalScore = Int(smoothedScore.rounded())

        let isAligned = distance < 0.068
        let noBlockingIssue = zoomSuggestion == .none && vision.lighting.clutterEdges.isEmpty
        let optimalCandidate = finalScore >= 84 && isAligned && effectiveHorizon.isLevel && noBlockingIssue
        let keepOptimal = wasOptimal && finalScore >= 76 && distance < 0.09 && abs(effectiveHorizon.rollDegrees) <= 3.2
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
            scene: scene,
            appliedRule: appliedRule,
            activeMaster: activeMaster,
            dx: dx,
            dy: dy,
            distance: distance,
            zoomSuggestion: zoomSuggestion,
            headroomWarning: headroomWarning,
            directorTip: directorTip,
            horizon: effectiveHorizon,
            lighting: vision.lighting,
            isOptimal: isOptimal
        )

        return CompositionFeedback(
            scene: scene,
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
            primaryHint: primaryHint,
            secondaryHint: secondaryHint
        )
    }

    /// 连续 6 帧（约 0.65 秒）命中同一新大师才切换，防止画面轻微晃动时大师名称频繁抖动
    private func stabilizeAutoMaster(candidate: MasterStyle) -> MasterStyle {
        if candidate.id == stableAutoMaster.id {
            pendingAutoMasterID = nil
            pendingAutoMasterHits = 0
            return stableAutoMaster
        }
        if pendingAutoMasterID == candidate.id {
            pendingAutoMasterHits += 1
            if pendingAutoMasterHits >= 6 {
                stableAutoMaster = candidate
                pendingAutoMasterID = nil
                pendingAutoMasterHits = 0
            }
        } else {
            pendingAutoMasterID = candidate.id
            pendingAutoMasterHits = 1
        }
        return stableAutoMaster
    }

    // MARK: - 场景与主体定位

    private func detectSceneAndSubject(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        elements: [SemanticTag]
    ) -> (SceneCategory, CGRect?, CGPoint?) {
        // 0. 用户轻点锁定的 60fps 光流死锁目标最高优先级
        if let lockedBox = vision.trackedLockedBox, let label = vision.lockedObjectLabel {
            let anchor = CGPoint(x: lockedBox.midX, y: lockedBox.midY)
            let scene: SceneCategory = (label == "人物" || label == "人像") ? .portrait : .stillLife
            return (scene, lockedBox, anchor)
        }

        // 1. 人像优先
        if let primaryFace = vision.faceRects.first {
            let matchedHuman = vision.humanRects.first { $0.intersects(primaryFace) }
            let rect = matchedHuman ?? primaryFace
            let eyeAnchor = CGPoint(
                x: primaryFace.midX,
                y: primaryFace.minY + primaryFace.height * 0.42
            )
            return (.portrait, rect, eyeAnchor)
        }

        if let primaryHuman = vision.humanRects.first,
           primaryHuman.width * primaryHuman.height > 0.035 {
            let upperAnchor = CGPoint(
                x: primaryHuman.midX,
                y: primaryHuman.minY + primaryHuman.height * 0.24
            )
            return (.portrait, primaryHuman, upperAnchor)
        }

        // 1b. CoreML YOLO11m 精准物体 + 60fps 硬件光流平滑框优先于粗糙热力图
        if let trackedAuto = vision.trackedLockedBox, !vision.yoloObjects.isEmpty {
            let topObj = vision.yoloObjects.first!
            let isPet = ["cat", "dog", "bird", "horse", "sheep", "cow", "bear"].contains(topObj.label)
            let anchor = CGPoint(
                x: trackedAuto.midX,
                y: isPet ? (trackedAuto.minY + trackedAuto.height * 0.35) : trackedAuto.midY
            )
            return (isPet ? .pet : .stillLife, trackedAuto, anchor)
        }

        // 2. 精准萌宠定位（VNRecognizeAnimalsRequest）
        if let primaryPet = vision.animalRects.first {
            let petAnchor = CGPoint(
                x: primaryPet.midX,
                y: primaryPet.minY + primaryPet.height * 0.35
            )
            return (.pet, primaryPet, petAnchor)
        }

        // 3. 俯拍（美食/桌面美学）
        if horizon.isTopDown {
            if let salient = vision.salientRects.first {
                return (.topDown, salient, CGPoint(x: salient.midX, y: salient.midY))
            }
            return (.topDown, nil, nil)
        }

        let groups = Set(elements.map(\.group))
        let ids = Set(elements.map(\.id))

        if ids.contains("night") || ids.contains("neon") || ids.contains("starry") || vision.lighting.averageLuma < 0.16 {
            if let salient = vision.salientRects.first, salient.width * salient.height < 0.55 {
                return (.night, salient, CGPoint(x: salient.midX, y: salient.midY))
            }
            return (.night, nil, nil)
        }

        let hasUrban = groups.contains(.urban)
        let hasLandscape = groups.contains(.mountain) || groups.contains(.water) || groups.contains(.sky) || groups.contains(.cloudFog)
        let hasCloseup = groups.contains(.food) || ids.contains("flower") || ids.contains("sakura") || groups.contains(.object)

        if let salient = vision.salientRects.first {
            let area = salient.width * salient.height
            if (hasLandscape || hasUrban) && !hasCloseup && area > 0.46 {
                return (hasUrban ? .architecture : .landscape, nil, nil)
            }
            if area >= 0.02 && area <= 0.78 {
                let category: SceneCategory
                if hasCloseup {
                    category = .stillLife
                } else if hasUrban {
                    category = .architecture
                } else if hasLandscape {
                    category = .landscape
                } else {
                    category = .stillLife
                }
                return (category, salient, CGPoint(x: salient.midX, y: salient.midY))
            }
        }

        return (hasUrban ? .architecture : .landscape, nil, nil)
    }

    // MARK: - 智能导演：7 大当代构图自动匹配

    private func chooseCompositionRule(
        preferred: CompositionRule,
        scene: SceneCategory,
        elements: [SemanticTag],
        gaze: GazeDirection,
        frameBox: CGRect?,
        lighting: LightingDiagnosis,
        horizon: HorizonStatus
    ) -> CompositionRule {
        guard preferred == .auto else { return preferred }

        let ids = Set(elements.map(\.id))
        let groups = Set(elements.map(\.group))

        // 1. 人物明显转头侧望 → 电影感视线留白
        if scene == .portrait && gaze != .none {
            return .negativeSpace
        }
        // 2. 检测到真实门窗/拱门外框 → 画中画框式构图
        if frameBox != nil {
            return .frameInFrame
        }
        // 3. 道路/桥梁/走廊/街景 → 引导线透视
        if ids.contains("leading") || ids.contains("bridge") || ids.contains("street") {
            return .leadingLines
        }
        // 4. 湖泊倒影/俯拍/古建地标 → 对称倒影
        if horizon.isTopDown || ids.contains("lake") || ids.contains("landmark") {
            return .symmetry
        }
        // 5. 背景极简纯净（天空/白墙/极简海面）→ 负空间极简构图
        if lighting.backgroundCleanliness > 0.72 && (scene == .portrait || scene == .stillLife || scene == .pet) {
            return .negativeSpace
        }
        // 6. 建筑几何/车船动感 → 对角线张力
        if scene == .architecture || ids.contains("vehicle") || ids.contains("transit") {
            return .diagonal
        }
        // 7. 美食/花卉/萌宠/人像/山峦 → 黄金螺旋（比九宫格更高级的黄金比例动势）
        if scene == .portrait || scene == .pet || scene == .stillLife || groups.contains(.food) || ids.contains("flower") || ids.contains("mountain") {
            return .goldenSpiral
        }
        return .ruleOfThirds
    }

    // MARK: - 目标构图锚点计算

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
        frameBox: CGRect?
    ) -> CGPoint {
        switch rule {
        case .goldenSpiral, .auto:
            return spiral.focalPoint

        case .negativeSpace:
            // 有视线时，把人物放到视线反侧，给视线前方留 2/3 呼吸负空间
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
                return CGPoint(x: box.midX, y: box.midY)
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
            return CGPoint(x: 0.5, y: (scene == .portrait) ? 0.42 : 0.5)

        case .leadingLines:
            return CGPoint(x: 0.5, y: 0.382)

        case .ruleOfThirds:
            let candidates = (scene == .portrait || scene == .pet) ? portraitThirdPoints : thirdPoints
            return candidates.min {
                hypot($0.x - subjectAnchor.x, $0.y - subjectAnchor.y) <
                hypot($1.x - subjectAnchor.x, $1.y - subjectAnchor.y)
            } ?? CGPoint(x: 0.5, y: 0.5)
        }
    }

    private func findOuterFrameBox(frameRects: [CGRect], subjectRect: CGRect?) -> CGRect? {
        guard !frameRects.isEmpty else { return nil }
        if let subject = subjectRect {
            // 优先选能包裹主体的门窗外框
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
        // 负空间极简构图允许主体占比更小（营造留白美感）
        if rule == .negativeSpace {
            if area < 0.025 { return .zoomIn }
            if area > 0.52 { return .zoomOut }
            return .none
        }
        switch scene {
        case .portrait, .pet:
            if area < 0.05 { return .zoomIn }
            if area > 0.72 { return .zoomOut }
        case .stillLife, .topDown:
            if area < 0.055 { return .zoomIn }
            if area > 0.68 { return .zoomOut }
        case .landscape, .architecture, .night, .scanning:
            break
        }
        return .none
    }

    private func evaluateHeadroom(rect: CGRect, scene: SceneCategory) -> String? {
        guard scene == .portrait else { return nil }
        if rect.minY < 0.04 { return "头顶偏挤，镜头略微上抬" }
        if rect.minY > 0.44 { return "头顶留白过多，镜头稍微下压" }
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
        detectedElements: [SemanticTag]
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

        smoothedScore = smoothedScore * (1.0 - scoreAlpha) + rawScore * scoreAlpha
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
            primaryHint: primaryHint,
            secondaryHint: secondaryHint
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

        let threshold: CGFloat = 0.055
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

    // MARK: - 云台级自适应阻尼平滑 & 滞回防跳算法

    private func updateStableSubject(
        rawRect: CGRect,
        rawAnchor: CGPoint,
        isLockedByUser: Bool = false
    ) -> (CGRect, CGPoint) {
        guard let prevRect = smoothedSubjectRect, let prevAnchor = smoothedSubjectAnchor else {
            smoothedSubjectRect = rawRect
            smoothedSubjectAnchor = rawAnchor
            return (rawRect, rawAnchor)
        }

        let jumpDist = hypot(rawAnchor.x - prevAnchor.x, rawAnchor.y - prevAnchor.y)

        // 用户手动点击锁定时跳过离群拦截，立刻丝滑吸附到新锁定目标
        if !isLockedByUser && jumpDist > 0.20 {
            if let pending = pendingOutlierAnchor,
               hypot(rawAnchor.x - pending.x, rawAnchor.y - pending.y) < 0.11 {
                pendingOutlierHits += 1
                pendingOutlierAnchor = rawAnchor
                if pendingOutlierHits < 3 {
                    return (prevRect, prevAnchor)
                }
                pendingOutlierAnchor = nil
                pendingOutlierHits = 0
            } else {
                pendingOutlierAnchor = rawAnchor
                pendingOutlierHits = 1
                return (prevRect, prevAnchor)
            }
        } else {
            pendingOutlierAnchor = nil
            pendingOutlierHits = 0
        }

        // 速度自适应阻尼（One-Euro 思路）：微抖死区内近乎冻结，大位移时顺滑跟进
        let pointAlpha: CGFloat
        if jumpDist < 0.012 {
            pointAlpha = 0.04
        } else if jumpDist < 0.045 {
            pointAlpha = 0.11
        } else {
            pointAlpha = min(0.24, 0.11 + (jumpDist - 0.045) * 0.9)
        }
        let rectAlpha = pointAlpha * 0.85

        let nextAnchor = CGPoint(
            x: prevAnchor.x + (rawAnchor.x - prevAnchor.x) * pointAlpha,
            y: prevAnchor.y + (rawAnchor.y - prevAnchor.y) * pointAlpha
        )
        let nextRect = CGRect(
            x: prevRect.origin.x + (rawRect.origin.x - prevRect.origin.x) * rectAlpha,
            y: prevRect.origin.y + (rawRect.origin.y - prevRect.origin.y) * rectAlpha,
            width: prevRect.size.width + (rawRect.size.width - prevRect.size.width) * rectAlpha,
            height: prevRect.size.height + (rawRect.size.height - prevRect.size.height) * rectAlpha
        )

        smoothedSubjectAnchor = nextAnchor
        smoothedSubjectRect = nextRect
        return (nextRect, nextAnchor)
    }

    private func stabilizeSpiral(candidate: SpiralOrientation, subjectAnchor: CGPoint) -> SpiralOrientation {
        guard let locked = lockedSpiralOrientation else {
            lockedSpiralOrientation = candidate
            return candidate
        }
        if locked == candidate { return locked }
        let distLocked = hypot(locked.focalPoint.x - subjectAnchor.x, locked.focalPoint.y - subjectAnchor.y)
        let distCandidate = hypot(candidate.focalPoint.x - subjectAnchor.x, candidate.focalPoint.y - subjectAnchor.y)
        // 新象限焦点必须比当前明显更近 (> 0.09) 才切换，彻底杜绝中线来回翻转
        if distCandidate + 0.09 < distLocked {
            lockedSpiralOrientation = candidate
            return candidate
        }
        return locked
    }

    private func stabilizeAndSmoothTargetAnchor(
        candidate: CGPoint,
        subjectAnchor: CGPoint,
        contextKey: String
    ) -> CGPoint {
        if lastAnchorRuleID != contextKey {
            lastAnchorRuleID = contextKey
            lockedRawTargetAnchor = candidate
        } else if let locked = lockedRawTargetAnchor {
            let lockedDistToSubj = hypot(locked.x - subjectAnchor.x, locked.y - subjectAnchor.y)
            let candDistToSubj = hypot(candidate.x - subjectAnchor.x, candidate.y - subjectAnchor.y)
            let moveBetweenTargets = hypot(candidate.x - locked.x, candidate.y - locked.y)
            // 若目标点只是小幅随框移动 (< 0.08) 或新目标显著更近 (> 0.085)，才更新锁定目标
            if moveBetweenTargets < 0.08 || (candDistToSubj + 0.085 < lockedDistToSubj) {
                lockedRawTargetAnchor = candidate
            }
        } else {
            lockedRawTargetAnchor = candidate
        }

        let goal = lockedRawTargetAnchor ?? candidate
        guard let prev = smoothedTargetAnchor else {
            smoothedTargetAnchor = goal
            return goal
        }
        let d = hypot(goal.x - prev.x, goal.y - prev.y)
        if d < 0.004 { return prev }
        let alpha: CGFloat = 0.16
        let next = CGPoint(
            x: prev.x + (goal.x - prev.x) * alpha,
            y: prev.y + (goal.y - prev.y) * alpha
        )
        smoothedTargetAnchor = next
        return next
    }

    private func smoothBox(current: CGRect) -> CGRect {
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
}
