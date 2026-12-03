import CoreGraphics
import Foundation
import QuartzCore

/// AI 智拍副驾可执行动作类型
enum AICopilotActionKind: Equatable {
    case switchMode(ShootingMode)
    case setZoom(CGFloat)
    case adjustEV(Float)
    case switchAspectRatio(AspectRatioMode)
    case stabilizeHint
}

/// 单条高置信度「AI 智拍副驾」一键执行建议
struct AICopilotRecommendation: Equatable, Identifiable {
    let id: String
    let badge: String
    let title: String
    let symbolName: String
    let action: AICopilotActionKind
    let priority: Int
}

/// GS Frame v6.0 世界级「AI 智拍副驾」导演中枢：
/// - 实时融合场景语义、主体景别、直方图高光/暗部、手持抖动、横竖屏姿态与光学曝光参数
/// - 输出防抖、带冷却期的一键采纳导演胶囊（绝不频繁闪烁干扰取景）
/// - 支持「AI 全托管 (Auto-Pilot)」自动高光保护 EV 守护与防糊片预警
final class AISmartSuiteDirector {
    private var pendingCandidateID: String?
    private var pendingStartTime: CFTimeInterval = 0
    private var activeRecommendation: AICopilotRecommendation?
    private var dismissedCooldowns: [String: CFTimeInterval] = [:]

    private var lastSubjectAnchor: CGPoint?
    private var lastSubjectTime: CFTimeInterval = 0
    private var smoothedSubjectSpeed: Double = 0

    private var lastAutopilotAdjustTime: CFTimeInterval = 0

    func reset() {
        pendingCandidateID = nil
        pendingStartTime = 0
        activeRecommendation = nil
        lastSubjectAnchor = nil
        lastSubjectTime = 0
        smoothedSubjectSpeed = 0
    }

    /// 用户点击采纳或手动关闭后，对同类建议静默 14 秒避免重复打扰
    func markHandled(_ recommendationID: String, now: CFTimeInterval = CACurrentMediaTime()) {
        dismissedCooldowns[recommendationID] = now + 14.0
        if activeRecommendation?.id == recommendationID {
            activeRecommendation = nil
        }
        pendingCandidateID = nil
    }

    /// 评估当前画面并生成最高优先级的一键执行建议（带 1.2s 稳定防抖）
    func evaluate(
        feedback: CompositionFeedback,
        telemetry: OpticalTelemetry,
        shootingMode: ShootingMode,
        aspectRatio: AspectRatioMode,
        displayZoom: CGFloat,
        maxZoom: CGFloat,
        isManualExposure: Bool,
        isAutopilotEnabled: Bool,
        now: CFTimeInterval
    ) -> AICopilotRecommendation? {
        // 估算主体平面运动速度（用于触发 AI 连拍防糊片建议）
        if let anchor = feedback.subjectAnchor {
            if let prev = lastSubjectAnchor, lastSubjectTime > 0 {
                let dt = max(0.05, now - lastSubjectTime)
                let dist = hypot(Double(anchor.x - prev.x), Double(anchor.y - prev.y))
                let speed = dist / dt
                smoothedSubjectSpeed = smoothedSubjectSpeed * 0.72 + speed * 0.28
            }
            lastSubjectAnchor = anchor
            lastSubjectTime = now
        } else {
            smoothedSubjectSpeed *= 0.85
            lastSubjectAnchor = nil
        }

        let loc = LocalizationManager.shared
        var candidates: [AICopilotRecommendation] = []

        // 1. 强逆光或大光比（高光溢出 + 暗部偏暗）-> 建议一键切「智能 HDR」
        let isHighDynamicRange = feedback.lighting.isBacklit
            || (feedback.lighting.overexposedRatio > 0.11 && feedback.lighting.underexposedRatio > 0.14)
        if isHighDynamicRange && shootingMode != .smartHDR {
            candidates.append(AICopilotRecommendation(
                id: "mode_smart_hdr",
                badge: "HDR",
                title: loc.t("逆光大光比 · 切智能 HDR", en: "High Contrast · Smart HDR", ja: "逆光 · スマートHDR"),
                symbolName: "sun.max.trianglebadge.exclamationmark",
                action: .switchMode(.smartHDR),
                priority: 95
            ))
        }

        // 2. 纯高光严重过曝且未手动锁曝光/未开启全托管 -> 一键压高光 -0.7EV
        if !isManualExposure && !isAutopilotEnabled && feedback.lighting.overexposedRatio > 0.16 && telemetry.exposureBias > -0.45 {
            candidates.append(AICopilotRecommendation(
                id: "ev_protect_highlights",
                badge: "-0.7EV",
                title: loc.t("高光偏爆 · 一键压 -0.7EV", en: "Highlights Clipping · -0.7EV", ja: "白飛び警告 · -0.7EV"),
                symbolName: "sun.min.fill",
                action: .adjustEV(-0.7),
                priority: 90
            ))
        }

        // 3. 画面整体过暗且高光安全 -> 一键提亮 +0.7EV
        if !isManualExposure && !isAutopilotEnabled && feedback.lighting.underexposedRatio > 0.42 && feedback.lighting.overexposedRatio < 0.03 && telemetry.exposureBias < 0.45 {
            candidates.append(AICopilotRecommendation(
                id: "ev_lift_shadows",
                badge: "+0.7EV",
                title: loc.t("暗部偏暗 · 一键提 +0.7EV", en: "Underexposed · +0.7EV", ja: "露出不足 · +0.7EV"),
                symbolName: "sun.max.fill",
                action: .adjustEV(0.7),
                priority: 82
            ))
        }

        // 4. 高速运动主体（宠物/奔跑/街拍抓拍）-> 建议一键切 AI 连拍优选
        if smoothedSubjectSpeed > 0.38 && shootingMode != .burst && shootingMode != .longExposure {
            candidates.append(AICopilotRecommendation(
                id: "mode_ai_burst",
                badge: "BURST",
                title: loc.t("高速运动 · 切 AI 连拍优选", en: "Fast Motion · AI Burst", ja: "動体検知 · AI 連写"),
                symbolName: "square.stack.3d.forward.dottedline",
                action: .switchMode(.burst),
                priority: 86
            ))
        }

        // 5. 人像特写 / 半身人像 -> 建议一键切大光圈 f/1.4 光学散景
        if feedback.scene == .portrait,
           let rect = feedback.subjectRect,
           rect.width * rect.height > 0.09,
           shootingMode == .photo {
            candidates.append(AICopilotRecommendation(
                id: "mode_aperture_portrait",
                badge: "f/1.4",
                title: loc.t("人像主体 · 切大光圈散景", en: "Portrait · Optical Bokeh", ja: "人物検知 · 大口径ボケ"),
                symbolName: "camera.aperture",
                action: .switchMode(.aperture),
                priority: 76
            ))
        }

        // 6. 主体过小偏远 -> 建议一键切 2x 黄金人像/特写焦段
        if feedback.zoomSuggestion == .zoomIn,
           displayZoom < 1.65,
           maxZoom >= 2.0 {
            candidates.append(AICopilotRecommendation(
                id: "zoom_2x_golden",
                badge: "2×",
                title: loc.t("主体偏远 · 切 2× 黄金焦段", en: "Distant Subject · 2× Lens", ja: "被写体が遠い · 2× 望遠"),
                symbolName: "plus.magnifyingglass",
                action: .setZoom(2.0),
                priority: 72
            ))
        }

        // 7. 夜景手持低快门且手稳 -> 建议切慢门夜景降噪/流光
        if feedback.scene == .night,
           telemetry.handShakeRate < 0.14,
           shootingMode == .photo {
            candidates.append(AICopilotRecommendation(
                id: "mode_night_slow",
                badge: "SLOW",
                title: loc.t("夜景手持稳 · 切慢门纯净降噪", en: "Steady Night · Slow Stack", ja: "夜景安定 · スロー降噪"),
                symbolName: "moon.stars.fill",
                action: .switchMode(.longExposure),
                priority: 70
            ))
        }

        // 8. 横屏风光/建筑且当前为 4:3 -> 建议切 16:9 电影宽幅
        if feedback.horizon.orientation.isLandscape,
           (feedback.scene == .landscape || feedback.scene == .architecture),
           aspectRatio == .full {
            candidates.append(AICopilotRecommendation(
                id: "ratio_landscape_16x9",
                badge: "16:9",
                title: loc.t("横屏风光 · 切 16:9 电影宽幅", en: "Landscape · 16:9 Cinema", ja: "横画面風景 · 16:9 シネマ"),
                symbolName: "aspectratio",
                action: .switchAspectRatio(.wide16x9),
                priority: 62
            ))
        }

        // 9. 低光慢快门防抖预警
        if telemetry.isShakeWarning {
            candidates.append(AICopilotRecommendation(
                id: "stabilize_warning",
                badge: "稳",
                title: loc.t("快门偏慢 · 请双手稳住机身", en: "Slow Shutter · Hold Steady", ja: "手ブレ注意 · しっかり固定"),
                symbolName: "hand.raised.fingers.spread",
                action: .stabilizeHint,
                priority: 88
            ))
        }

        // 过滤冷却中的建议并取最高优先级
        let valid = candidates
            .filter { (dismissedCooldowns[$0.id] ?? 0) <= now }
            .sorted { $0.priority > $1.priority }

        guard let top = valid.first else {
            pendingCandidateID = nil
            activeRecommendation = nil
            return nil
        }

        // 若与当前激活建议相同，保持稳定显示
        if activeRecommendation?.id == top.id {
            activeRecommendation = top
            return top
        }

        // 新建议需持续稳定 1.15s（防抖预警 0.45s）才弹出，彻底杜绝闪烁
        let holdDuration: CFTimeInterval = (top.action == .stabilizeHint) ? 0.45 : 1.15
        if pendingCandidateID == top.id {
            if now - pendingStartTime >= holdDuration {
                activeRecommendation = top
                pendingCandidateID = nil
            }
        } else {
            pendingCandidateID = top.id
            pendingStartTime = now
        }

        return activeRecommendation
    }

    /// AI 全托管 (Auto-Pilot) 自动高光保护与暗部平衡 EV 计算（1.8s 阻尼限频，杜绝测光呼吸）
    func computeAutopilotEVTarget(
        lighting: LightingDiagnosis,
        currentEV: Float,
        isManualExposure: Bool,
        isAutopilotEnabled: Bool,
        now: CFTimeInterval
    ) -> Float? {
        guard isAutopilotEnabled, !isManualExposure else { return nil }
        guard now - lastAutopilotAdjustTime >= 1.8 else { return nil }

        let targetEV: Float
        if lighting.overexposedRatio > 0.18 {
            targetEV = -0.8
        } else if lighting.overexposedRatio > 0.11 {
            targetEV = -0.4
        } else if lighting.underexposedRatio > 0.42 && lighting.overexposedRatio < 0.03 {
            targetEV = 0.5
        } else {
            targetEV = 0.0
        }

        if abs(targetEV - currentEV) >= 0.25 {
            lastAutopilotAdjustTime = now
            // 平滑步进，避免画面突然跳暗/跳亮
            let stepped = currentEV + (targetEV - currentEV) * 0.65
            return max(-1.0, min(0.7, (stepped * 10).rounded() / 10.0))
        }
        return nil
    }
}
