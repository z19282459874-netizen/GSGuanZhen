import CoreGraphics
import Foundation

/// 实时 AI 构图决策与评分引擎
/// 包含场景自动识别、最优构图锚点匹配、EMA 平滑防抖与自然语言方向引导
final class CompositionEngine {
    private let semanticClassifier = SemanticClassifier()

    // EMA 平滑状态，防止取景器上的引导框与箭头高频抖动
    private var smoothedSubjectRect: CGRect?
    private var smoothedSubjectAnchor: CGPoint?
    private var smoothedScore: Double = 60
    private var wasOptimal: Bool = false

    private let rectAlpha: CGFloat = 0.28
    private let scoreAlpha: Double = 0.25

    // 三分法四个黄金交点（归一化坐标）
    private let thirdPoints: [CGPoint] = [
        CGPoint(x: 1.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 1.0 / 3.0, y: 2.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 2.0 / 3.0)
    ]

    // 人像优先上方两个三分交点，保证眼神线位于画面上三分之一处
    private let portraitThirdPoints: [CGPoint] = [
        CGPoint(x: 1.0 / 3.0, y: 1.0 / 3.0),
        CGPoint(x: 2.0 / 3.0, y: 1.0 / 3.0)
    ]

    func reset() {
        smoothedSubjectRect = nil
        smoothedSubjectAnchor = nil
        smoothedScore = 60
        wasOptimal = false
        semanticClassifier.reset()
    }

    func evaluate(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        preferredRule: CompositionRule
    ) -> CompositionFeedback {
        // 0. 万物语义元素识别（山、水、天、地、云、雾、花、城、宠、食等）
        let hasPerson = !vision.faceRects.isEmpty || !vision.humanRects.isEmpty
        let detectedElements = semanticClassifier.update(
            rawObservations: vision.classifications,
            hasPerson: hasPerson
        )

        // 1. 场景分类 & 主体提取
        let (scene, rawRect, rawAnchor) = detectSceneAndSubject(
            vision: vision,
            horizon: horizon,
            elements: detectedElements
        )

        // 2. 决定当前生效的构图规则
        let appliedRule: CompositionRule
        switch preferredRule {
        case .auto:
            switch scene {
            case .topDown:
                appliedRule = .center
            case .stillLife:
                // 面积较大的静物适合中心构图，中小静物适合三分法
                let area = rawRect.map { $0.width * $0.height } ?? 0
                appliedRule = area > 0.22 ? .center : .ruleOfThirds
            case .portrait, .landscape, .scanning:
                appliedRule = .ruleOfThirds
            }
        case .ruleOfThirds, .center:
            appliedRule = preferredRule
        }

        // 3. 融合视觉地平线与陀螺仪倾角（风景模式下优先参考高置信度地平线）
        let effectiveHorizon: HorizonStatus
        if scene == .landscape, !horizon.isTopDown, let visionAngle = vision.visionHorizonDegrees {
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

        // 4. 若为纯风景且没有明显局部主体，重点引导水平线与稳定构图
        guard let rawRect, let rawAnchor else {
            smoothedSubjectRect = nil
            smoothedSubjectAnchor = nil
            return evaluateLandscapeOnly(
                scene: scene == .scanning ? .landscape : scene,
                appliedRule: appliedRule,
                horizon: effectiveHorizon,
                detectedElements: detectedElements
            )
        }

        // 5. 对主体框与锚点进行指数平滑滤波
        let subjectRect = smoothRect(current: rawRect)
        let subjectAnchor = smoothPoint(current: rawAnchor)

        // 6. 选择最优构图目标锚点
        let targetAnchor = selectTargetAnchor(
            subjectAnchor: subjectAnchor,
            scene: scene,
            rule: appliedRule
        )

        // 7. 计算对齐位移向量（屏幕坐标：主体 -> 目标锚点）
        let dx = targetAnchor.x - subjectAnchor.x
        let dy = targetAnchor.y - subjectAnchor.y
        let distance = hypot(dx, dy)
        let alignmentVector = CGVector(dx: dx, dy: dy)

        // 8. 计算景别/距离与边缘裁切建议
        let area = subjectRect.width * subjectRect.height
        let zoomSuggestion = evaluateZoom(rect: subjectRect, area: area, scene: scene)
        let headroomWarning = evaluateHeadroom(rect: subjectRect, scene: scene)

        // 9. 综合打分（满分 100）
        // 位置对齐分（最高 50 分）
        let alignmentScore = max(0.0, 50.0 * (1.0 - min(Double(distance) / 0.32, 1.0)))
        // 水平稳定分（最高 25 分）
        let levelScore: Double
        if effectiveHorizon.isTopDown {
            let err = hypot(Double(effectiveHorizon.topDownOffset.x), Double(effectiveHorizon.topDownOffset.y))
            levelScore = max(0.0, 25.0 * (1.0 - min(err / 0.45, 1.0)))
        } else {
            levelScore = max(0.0, 25.0 * (1.0 - min(abs(effectiveHorizon.rollDegrees) / 14.0, 1.0)))
        }
        // 景别与留白分（最高 25 分）
        var framingScore = 25.0
        if zoomSuggestion != .none { framingScore -= 12.0 }
        if headroomWarning != nil { framingScore -= 8.0 }

        let rawTotal = max(0.0, min(100.0, alignmentScore + levelScore + framingScore))
        smoothedScore = smoothedScore * (1.0 - scoreAlpha) + rawTotal * scoreAlpha
        let finalScore = Int(smoothedScore.rounded())

        // 10. 滞回判定是否达标（防止临界值反复震动）
        let isAligned = distance < 0.068
        let optimalCandidate = finalScore >= 84 && isAligned && effectiveHorizon.isLevel && zoomSuggestion == .none
        let keepOptimal = wasOptimal && finalScore >= 76 && distance < 0.09 && abs(effectiveHorizon.rollDegrees) <= 3.2
        let isOptimal = optimalCandidate || keepOptimal
        wasOptimal = isOptimal

        // 11. 生成清晰易懂的动态引导文案（融合语义元素专属贴士）
        let semanticTip = SemanticClassifier.contextualTip(
            for: detectedElements,
            isTopDown: effectiveHorizon.isTopDown
        )
        let (primaryHint, secondaryHint) = buildHints(
            scene: scene,
            appliedRule: appliedRule,
            dx: dx,
            dy: dy,
            distance: distance,
            zoomSuggestion: zoomSuggestion,
            headroomWarning: headroomWarning,
            semanticTip: semanticTip,
            horizon: effectiveHorizon,
            isOptimal: isOptimal
        )

        return CompositionFeedback(
            scene: scene,
            appliedRule: appliedRule,
            score: finalScore,
            isOptimal: isOptimal,
            detectedElements: detectedElements,
            subjectRect: subjectRect,
            subjectAnchor: subjectAnchor,
            targetAnchor: targetAnchor,
            alignmentVector: alignmentVector,
            zoomSuggestion: zoomSuggestion,
            horizon: effectiveHorizon,
            primaryHint: primaryHint,
            secondaryHint: secondaryHint
        )
    }

    // MARK: - 场景与主体识别

    private func detectSceneAndSubject(
        vision: VisionFrameResult,
        horizon: HorizonStatus,
        elements: [SemanticTag]
    ) -> (SceneCategory, CGRect?, CGPoint?) {
        // 1. 优先识别人像（人脸 + 人体）
        if let primaryFace = vision.faceRects.first {
            // 如果同时检测到包含该人脸的人体框，使用人体框作为边界、人脸中心偏上作为视觉锚点
            let matchedHuman = vision.humanRects.first { $0.intersects(primaryFace) }
            let rect = matchedHuman ?? primaryFace
            let eyeAnchor = CGPoint(
                x: primaryFace.midX,
                y: primaryFace.minY + primaryFace.height * 0.42
            )
            return (.portrait, rect, eyeAnchor)
        }

        if let primaryHuman = vision.humanRects.first,
           primaryHuman.width * primaryHuman.height > 0.04 {
            let upperAnchor = CGPoint(
                x: primaryHuman.midX,
                y: primaryHuman.minY + primaryHuman.height * 0.24
            )
            return (.portrait, primaryHuman, upperAnchor)
        }

        // 2. 俯拍姿态（美食/桌面静物）
        if horizon.isTopDown {
            if let salient = vision.salientRects.first {
                return (.topDown, salient, CGPoint(x: salient.midX, y: salient.midY))
            }
            return (.topDown, nil, nil)
        }

        // 3. 若识别到明显的宏大自然风光元素（山/水/天/云/雾/城）且无美食/萌宠/花卉近景，优先按风景引导
        let landscapeGroups: Set<SemanticGroup> = [.mountain, .water, .sky, .cloudFog]
        let closeupGroups: Set<SemanticGroup> = [.food, .animal]
        let hasNatureLandscape = elements.contains { landscapeGroups.contains($0.group) }
        let hasCloseupSubject = elements.contains { closeupGroups.contains($0.group) || $0.id == "flower" }

        if let salient = vision.salientRects.first {
            let area = salient.width * salient.height
            if hasNatureLandscape && !hasCloseupSubject && area > 0.48 {
                return (.landscape, nil, nil)
            }
            // 如果显著性区域几乎铺满全屏（> 78%），视为宏大风景而非单一静物
            if area >= 0.025 && area <= 0.78 {
                let anchor = CGPoint(x: salient.midX, y: salient.midY)
                let category: SceneCategory = (hasNatureLandscape && !hasCloseupSubject) ? .landscape : .stillLife
                return (category, salient, anchor)
            }
        }

        // 4. 其余归类为风景/建筑
        return (.landscape, nil, nil)
    }

    // MARK: - 锚点选择

    private func selectTargetAnchor(
        subjectAnchor: CGPoint,
        scene: SceneCategory,
        rule: CompositionRule
    ) -> CGPoint {
        switch rule {
        case .center:
            return CGPoint(x: 0.5, y: 0.5)
        case .ruleOfThirds, .auto:
            let candidates = (scene == .portrait) ? portraitThirdPoints : thirdPoints
            return candidates.min { a, b in
                hypot(a.x - subjectAnchor.x, a.y - subjectAnchor.y) <
                hypot(b.x - subjectAnchor.x, b.y - subjectAnchor.y)
            } ?? CGPoint(x: 0.5, y: 0.5)
        }
    }

    // MARK: - 景别与留白评估

    private func evaluateZoom(rect: CGRect, area: CGFloat, scene: SceneCategory) -> ZoomSuggestion {
        switch scene {
        case .portrait:
            if area < 0.055 { return .zoomIn }
            if area > 0.72 { return .zoomOut }
        case .stillLife, .topDown:
            if area < 0.06 { return .zoomIn }
            if area > 0.68 { return .zoomOut }
        case .landscape, .scanning:
            break
        }
        return .none
    }

    private func evaluateHeadroom(rect: CGRect, scene: SceneCategory) -> String? {
        guard scene == .portrait else { return nil }
        if rect.minY < 0.04 {
            return "头顶略挤，镜头稍微上抬"
        }
        if rect.minY > 0.42 {
            return "头顶留白过多，镜头略微下压"
        }
        return nil
    }

    // MARK: - 纯风景（无单一主体）评估

    private func evaluateLandscapeOnly(
        scene: SceneCategory,
        appliedRule: CompositionRule,
        horizon: HorizonStatus,
        detectedElements: [SemanticTag]
    ) -> CompositionFeedback {
        let angleAbs = abs(horizon.rollDegrees)
        let rawScore: Double
        if horizon.isTopDown {
            let err = hypot(Double(horizon.topDownOffset.x), Double(horizon.topDownOffset.y))
            rawScore = max(35.0, min(96.0, 96.0 - err * 120.0))
        } else {
            rawScore = max(35.0, min(95.0, 95.0 - angleAbs * 4.2))
        }

        smoothedScore = smoothedScore * (1.0 - scoreAlpha) + rawScore * scoreAlpha
        let finalScore = Int(smoothedScore.rounded())
        let isOptimal = horizon.isLevel && finalScore >= 86
        wasOptimal = isOptimal

        let semanticTip = SemanticClassifier.contextualTip(
            for: detectedElements,
            isTopDown: horizon.isTopDown
        )

        let primaryHint: String
        let secondaryHint: String?

        if horizon.isTopDown {
            primaryHint = horizon.isLevel ? "俯拍已完全水平，可以拍摄" : "对齐中央十字保持桌面平行"
            secondaryHint = semanticTip ?? "将主体置于中心或三分线附近"
        } else if !horizon.isLevel {
            let dir = horizon.rollDegrees > 0 ? "向左微旋" : "向右微旋"
            primaryHint = "\(dir)调平地平线 (\(Int(angleAbs.rounded()))°)"
            secondaryHint = semanticTip ?? "将地平线放在上或下三分线处更出片"
        } else {
            primaryHint = "地平线已水平，构图稳健"
            secondaryHint = semanticTip ?? "建议让天空或地面占画面 1/3"
        }

        return CompositionFeedback(
            scene: scene,
            appliedRule: appliedRule,
            score: finalScore,
            isOptimal: isOptimal,
            detectedElements: detectedElements,
            subjectRect: nil,
            subjectAnchor: nil,
            targetAnchor: nil,
            alignmentVector: .zero,
            zoomSuggestion: .none,
            horizon: horizon,
            primaryHint: primaryHint,
            secondaryHint: secondaryHint
        )
    }

    // MARK: - 动态提示语生成

    private func buildHints(
        scene: SceneCategory,
        appliedRule: CompositionRule,
        dx: CGFloat,
        dy: CGFloat,
        distance: CGFloat,
        zoomSuggestion: ZoomSuggestion,
        headroomWarning: String?,
        semanticTip: String?,
        horizon: HorizonStatus,
        isOptimal: Bool
    ) -> (String, String?) {
        if isOptimal {
            return ("构图极佳，稳住快门拍摄", semanticTip)
        }

        var secondary: String? = nil

        // 水平倾角明显时给出次级或主提示
        if !horizon.isLevel {
            if horizon.isTopDown {
                secondary = "对齐中央十字保持俯拍水平"
            } else {
                let deg = Int(abs(horizon.rollDegrees).rounded())
                let dir = horizon.rollDegrees > 0 ? "向左微调水平" : "向右微调水平"
                secondary = "\(dir) \(deg)°"
            }
        } else if let headroomWarning {
            secondary = headroomWarning
        } else if let zoomLabel = zoomSuggestion.label {
            secondary = "建议\(zoomLabel)以优化画面占比"
        } else if let semanticTip {
            secondary = semanticTip
        }

        // 若水平偏差极大（> 6°），优先纠正水平
        if !horizon.isTopDown && abs(horizon.rollDegrees) > 6.0 {
            let deg = Int(abs(horizon.rollDegrees).rounded())
            let dir = horizon.rollDegrees > 0 ? "向左旋转" : "向右旋转"
            return ("\(dir)机身校正水平 (\(deg)°)", secondary)
        }

        // 计算相机需要移动的物理方向：
        // 注意：dx = target.x - subject.x
        // 若 dx > 0（目标在主体右侧），需让主体在画面中向右移动 → 镜头应向【左】移动！
        // 若 dy > 0（目标在主体下方），需让主体在画面中向下移动 → 镜头应向【上】抬！
        let threshold: CGFloat = 0.055
        if distance >= threshold {
            let horizontalDir: String?
            if dx > threshold {
                horizontalDir = "左移"
            } else if dx < -threshold {
                horizontalDir = "右移"
            } else {
                horizontalDir = nil
            }

            let verticalDir: String?
            if dy > threshold {
                verticalDir = "上抬"
            } else if dy < -threshold {
                verticalDir = "下压"
            } else {
                verticalDir = nil
            }

            let ruleText = appliedRule == .center ? "中心点" : "三分点"
            switch (horizontalDir, verticalDir) {
            case let (h?, v?):
                return ("镜头稍微\(h)并\(v)，对齐\(ruleText)", secondary)
            case let (h?, nil):
                return ("镜头稍微\(h)，对齐\(ruleText)", secondary)
            case let (nil, v?):
                return ("镜头稍微\(v)，对齐\(ruleText)", secondary)
            case (nil, nil):
                break
            }
        }

        if let zoomLabel = zoomSuggestion.label {
            return ("构图位置良好，建议\(zoomLabel)", secondary)
        }

        if let secondary {
            return (secondary, nil)
        }

        return ("微调机身，稳住\(scene.rawValue)构图", nil)
    }

    // MARK: - EMA 平滑辅助

    private func smoothRect(current: CGRect) -> CGRect {
        guard let prev = smoothedSubjectRect else {
            smoothedSubjectRect = current
            return current
        }
        let a = rectAlpha
        let next = CGRect(
            x: prev.origin.x + (current.origin.x - prev.origin.x) * a,
            y: prev.origin.y + (current.origin.y - prev.origin.y) * a,
            width: prev.size.width + (current.size.width - prev.size.width) * a,
            height: prev.size.height + (current.size.height - prev.size.height) * a
        )
        smoothedSubjectRect = next
        return next
    }

    private func smoothPoint(current: CGPoint) -> CGPoint {
        guard let prev = smoothedSubjectAnchor else {
            smoothedSubjectAnchor = current
            return current
        }
        let a = rectAlpha
        let next = CGPoint(
            x: prev.x + (current.x - prev.x) * a,
            y: prev.y + (current.y - prev.y) * a
        )
        smoothedSubjectAnchor = next
        return next
    }
}
