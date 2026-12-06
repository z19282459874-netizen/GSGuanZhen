import QuartzCore
import SwiftUI

/// v8.0 120Hz ProMotion 临界阻尼 + 卡尔曼速度微预测插值器（纯本地值更新，零 SwiftUI 整页重绘开销）：
/// 将 20–30fps 的异步 AI 检测/追踪坐标与 0.1° 水平仪倾角实时内插至 120Hz ProMotion 刷新率，
/// 彻底消除离散帧步进感，呈现苹果生态天花板级的液态玻璃跟手顺滑度。
final class OverlayDisplayInterpolator {
    struct DisplayState {
        let subjectRect: CGRect?
        let subjectAnchor: CGPoint?
        let targetAnchor: CGPoint?
        let framingBox: CGRect?
        let horizon: HorizonStatus
    }

    private var curRect: CGRect?
    private var curAnchor: CGPoint?
    private var curTarget: CGPoint?
    private var curFramingBox: CGRect?
    private var curRollDegrees: Double = 0
    private var curTopDownOffset: CGPoint = .zero

    // 卡尔曼速度估计（用于 120Hz 帧间微预测，严格限幅 ≤ 14ms 前瞻防过冲）
    private var lastRawAnchor: CGPoint?
    private var lastRawAnchorTime: CFTimeInterval = 0
    private var anchorVelocity: CGVector = .zero
    private var lastTickTime: CFTimeInterval = 0

    func step(
        now: CFTimeInterval,
        rawRect: CGRect?,
        rawAnchor: CGPoint?,
        rawTarget: CGPoint?,
        rawFramingBox: CGRect?,
        rawHorizon: HorizonStatus,
        isLocked: Bool
    ) -> DisplayState {
        let dt = lastTickTime > 0 ? max(1.0 / 160.0, min(0.05, now - lastTickTime)) : (1.0 / 120.0)
        lastTickTime = now

        // 1. 估计最新原始锚点速度（仅当 AI 推送新坐标时刷新）
        if let rawA = rawAnchor {
            if let prevRaw = lastRawAnchor {
                let dRaw = hypot(rawA.x - prevRaw.x, rawA.y - prevRaw.y)
                if dRaw > 0.0004 {
                    let obsDt = max(0.014, min(0.12, now - lastRawAnchorTime))
                    let vx = max(-1.6, min(1.6, (rawA.x - prevRaw.x) / obsDt))
                    let vy = max(-1.6, min(1.6, (rawA.y - prevRaw.y) / obsDt))
                    anchorVelocity = CGVector(
                        dx: anchorVelocity.dx * 0.45 + vx * 0.55,
                        dy: anchorVelocity.dy * 0.45 + vy * 0.55
                    )
                    lastRawAnchor = rawA
                    lastRawAnchorTime = now
                } else if (now - lastRawAnchorTime) > 0.06 {
                    // 静止自动衰减速度，杜绝漂移
                    anchorVelocity = CGVector(dx: anchorVelocity.dx * 0.65, dy: anchorVelocity.dy * 0.65)
                }
            } else {
                lastRawAnchor = rawA
                lastRawAnchorTime = now
                anchorVelocity = .zero
            }
        } else {
            lastRawAnchor = nil
            anchorVelocity = .zero
        }

        // 2. 120Hz 帧率无关指数临界阻尼插值（锁定时响应极快 τ=22ms，切换远距目标瞬间落位不拖尾）
        let anchorTau: Double = isLocked ? 0.022 : 0.028
        let rectTau: Double = isLocked ? 0.026 : 0.032
        let targetTau: Double = 0.030
        let horizonTau: Double = 0.022

        let aAnchor = CGFloat(1.0 - exp(-dt / anchorTau))
        let aRect = CGFloat(1.0 - exp(-dt / rectTau))
        let aTarget = CGFloat(1.0 - exp(-dt / targetTau))
        let aHorizon = 1.0 - exp(-dt / horizonTau)

        // 主体锚点（融合 12ms 限幅微预测）
        if let rawA = rawAnchor {
            let lead = min(0.012, max(0.0, now - lastRawAnchorTime) * 0.45)
            let predA = CGPoint(
                x: max(0.0, min(1.0, rawA.x + anchorVelocity.dx * lead)),
                y: max(0.0, min(1.0, rawA.y + anchorVelocity.dy * lead))
            )
            if let cur = curAnchor, hypot(predA.x - cur.x, predA.y - cur.y) < 0.34 {
                curAnchor = CGPoint(
                    x: cur.x + (predA.x - cur.x) * aAnchor,
                    y: cur.y + (predA.y - cur.y) * aAnchor
                )
            } else {
                curAnchor = predA
            }
        } else {
            curAnchor = nil
        }

        // 主体边界框
        if let rawR = rawRect {
            if let cur = curRect, hypot(rawR.midX - cur.midX, rawR.midY - cur.midY) < 0.34 {
                curRect = CGRect(
                    x: cur.origin.x + (rawR.origin.x - cur.origin.x) * aRect,
                    y: cur.origin.y + (rawR.origin.y - cur.origin.y) * aRect,
                    width: cur.size.width + (rawR.size.width - cur.size.width) * aRect,
                    height: cur.size.height + (rawR.size.height - cur.size.height) * aRect
                )
            } else {
                curRect = rawR
            }
        } else {
            curRect = nil
        }

        // 目标构图圆环
        if let rawT = rawTarget {
            if let cur = curTarget, hypot(rawT.x - cur.x, rawT.y - cur.y) < 0.40 {
                curTarget = CGPoint(
                    x: cur.x + (rawT.x - cur.x) * aTarget,
                    y: cur.y + (rawT.y - cur.y) * aTarget
                )
            } else {
                curTarget = rawT
            }
        } else {
            curTarget = nil
        }

        // 框式构图门窗外框
        if let rawF = rawFramingBox {
            if let cur = curFramingBox, hypot(rawF.midX - cur.midX, rawF.midY - cur.midY) < 0.35 {
                curFramingBox = CGRect(
                    x: cur.origin.x + (rawF.origin.x - cur.origin.x) * aRect,
                    y: cur.origin.y + (rawF.origin.y - cur.origin.y) * aRect,
                    width: cur.size.width + (rawF.size.width - cur.size.width) * aRect,
                    height: cur.size.height + (rawF.size.height - cur.size.height) * aRect
                )
            } else {
                curFramingBox = rawF
            }
        } else {
            curFramingBox = nil
        }

        // 0.1° 水平仪丝滑倾角插值（跨 ±180° 方向切换直接落位）
        if abs(rawHorizon.rollDegrees - curRollDegrees) > 30.0 {
            curRollDegrees = rawHorizon.rollDegrees
        } else {
            curRollDegrees += (rawHorizon.rollDegrees - curRollDegrees) * aHorizon
        }
        curTopDownOffset = CGPoint(
            x: curTopDownOffset.x + (rawHorizon.topDownOffset.x - curTopDownOffset.x) * CGFloat(aHorizon),
            y: curTopDownOffset.y + (rawHorizon.topDownOffset.y - curTopDownOffset.y) * CGFloat(aHorizon)
        )

        let smoothHorizon = HorizonStatus(
            rollDegrees: curRollDegrees,
            isLevel: rawHorizon.isLevel,
            isTopDown: rawHorizon.isTopDown,
            topDownOffset: curTopDownOffset,
            orientation: rawHorizon.orientation
        )

        return DisplayState(
            subjectRect: curRect,
            subjectAnchor: curAnchor,
            targetAnchor: curTarget,
            framingBox: curFramingBox,
            horizon: smoothHorizon
        )
    }
}

/// GS 观帧 / GS Frame v8.0 120Hz 液态玻璃像素级精准引导层
/// 独立订阅 TrackingOverlayStore + 局部 120Hz ProMotion 临界阻尼插值（全链路统一屏幕可见归一化坐标 + 磁吸对齐反馈）
struct CompositionOverlayView: View {
    @ObservedObject var store: TrackingOverlayStore
    let aspectRatioMode: AspectRatioMode
    let isGridVisible: Bool
    let isAIEnabled: Bool
    let focusIndicatorPoint: CGPoint?

    @State private var interpolator = OverlayDisplayInterpolator()

    private let optimalColor = GSTheme.lakeMist
    private let guideAccent = GSTheme.lakePrimary
    private let clutterWarningColor = GSTheme.alertCoral

    private func screenRect(_ normalized: CGRect, in size: CGSize) -> CGRect {
        CGRect(
            x: normalized.minX * size.width,
            y: normalized.minY * size.height,
            width: normalized.width * size.width,
            height: normalized.height * size.height
        )
    }

    private func screenPoint(_ normalized: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: normalized.x * size.width, y: normalized.y * size.height)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let activeColor = store.isOptimal ? optimalColor : guideAccent
            let activeNormFrame = TrackingOverlayStore.activeFrameRect(for: aspectRatioMode, screenSize: size)
            let activePixelFrame = screenRect(activeNormFrame, in: size)

            ZStack {
                // 1. 世界大师专属几何骨架 + 7 大当代构图矢量辅助线（严格贴合当前画幅有效裁切区）
                if isGridVisible {
                    ModernCompositionGridView(
                        geometry: store.activeOverlayGeometry,
                        rule: store.appliedRule,
                        spiralOrientation: store.spiralOrientation,
                        gazeDirection: store.gazeDirection,
                        isOptimal: store.isOptimal,
                        accentColor: activeColor
                    )
                    .frame(width: activePixelFrame.width, height: activePixelFrame.height)
                    .position(x: activePixelFrame.midX, y: activePixelFrame.midY)
                    .allowsHitTesting(false)
                }

                // 2. AI 实时引导可视化（v8.0 局部 120Hz ProMotion 卡尔曼预测 + 临界阻尼插值，零微步进、零整页重绘）
                if isAIEnabled {
                    let targetFPS = max(30.0, ThermalPerformanceGovernor.shared.currentPolicySnapshot.overlayTargetFPS)
                    let shouldTick120 = (store.subjectRect != nil || store.subjectAnchor != nil || abs(store.horizon.rollDegrees) > 0.08 || store.horizon.isTopDown)
                    TimelineView(.animation(minimumInterval: 1.0 / targetFPS, paused: !shouldTick120)) { _ in
                        let display = interpolator.step(
                            now: CACurrentMediaTime(),
                            rawRect: store.subjectRect,
                            rawAnchor: store.subjectAnchor,
                            rawTarget: store.targetAnchor,
                            rawFramingBox: store.framingBox,
                            rawHorizon: store.horizon,
                            isLocked: store.isTargetLocked
                        )

                        ZStack {
                            if !store.clutterEdges.isEmpty {
                                ClutterEdgeWarningView(
                                    edges: store.clutterEdges,
                                    warningColor: clutterWarningColor
                                )
                                .allowsHitTesting(false)
                            }

                            // 框式构图：高亮 Vision 真实检测到的门窗/建筑外框
                            if store.appliedRule == .frameInFrame, let box = display.framingBox {
                                let boxRect = screenRect(box, in: size)
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(
                                        activeColor.opacity(0.72),
                                        style: StrokeStyle(lineWidth: 1.3, dash: [7, 5])
                                    )
                                    .frame(width: max(60, boxRect.width), height: max(60, boxRect.height))
                                    .position(x: boxRect.midX, y: boxRect.midY)
                            }

                            // 120Hz 丝滑水平仪（常规水平线 / 俯拍双十字）
                            HorizonIndicatorView(
                                horizon: display.horizon,
                                optimalColor: optimalColor,
                                accentColor: guideAccent
                            )
                            .allowsHitTesting(false)

                            // 主体追踪极细光学四角框（双击死锁高亮实线 vs 自动轻提示柔和半透明）
                            if let rect = display.subjectRect {
                                let frameRect = screenRect(rect, in: size)
                                let displayTag = store.isTargetLocked ? store.lockedTargetLabel : store.subjectLabel
                                let boxOpacity: Double = store.isTargetLocked ? 1.0 : 0.62
                                ZStack(alignment: .topLeading) {
                                    SubjectCornerBox(color: activeColor.opacity(boxOpacity), isOptimal: store.isOptimal && store.isTargetLocked)

                                    if let tagText = displayTag, !tagText.isEmpty {
                                        if store.isTargetLocked {
                                            HStack(spacing: 3.5) {
                                                Image(systemName: "lock.fill")
                                                    .font(.system(size: 8, weight: .bold))
                                                Text(tagText)
                                                    .font(.system(size: 9.5, weight: .bold))
                                                    .lineLimit(1)
                                            }
                                            .foregroundColor(GSTheme.deepInk)
                                            .padding(.horizontal, 7.5)
                                            .padding(.vertical, 2.5)
                                            .background(GSTheme.lakeGradient)
                                            .overlay(Capsule().stroke(Color.white.opacity(0.45), lineWidth: 0.6))
                                            .clipShape(Capsule())
                                            .shadow(color: GSTheme.lakePrimary.opacity(0.45), radius: 5)
                                            .offset(y: -21)
                                        } else {
                                            HStack(spacing: 4) {
                                                Circle()
                                                    .fill(activeColor.opacity(0.85))
                                                    .frame(width: 4, height: 4)
                                                Text(tagText)
                                                    .font(.system(size: 9, weight: .medium))
                                                    .foregroundColor(.white.opacity(0.82))
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 6.5)
                                            .padding(.vertical, 2)
                                            .gsLiquidGlassCapsule(highlighted: false, tintOpacity: 0.34, shadowRadius: 3)
                                            .offset(y: -20)
                                        }
                                    }
                                }
                                .frame(width: max(36, frameRect.width), height: max(36, frameRect.height))
                                .position(x: frameRect.midX, y: frameRect.midY)
                                .animation(.easeOut(duration: 0.18), value: store.isTargetLocked)
                                .animation(.easeOut(duration: 0.22), value: store.isOptimal)
                            }

                            // 120Hz 目标锚点 + 磁吸对齐反馈 + 动态指引箭头
                            if let subjectPt = display.subjectAnchor,
                               let targetPt = display.targetAnchor {
                                let rawStart = screenPoint(subjectPt, in: size)
                                let end = screenPoint(targetPt, in: size)
                                let pixelDistance = hypot(end.x - rawStart.x, end.y - rawStart.y)
                                let guideOpacity: Double = store.isTargetLocked ? 1.0 : 0.68

                                // 进入 22pt 捕获半径时产生细腻的视觉磁吸吸附感
                                let isNearSnap = pixelDistance < 22
                                let snapWeight: CGFloat = isNearSnap ? max(0, (1.0 - pixelDistance / 22.0) * 0.45) : 0
                                let start = CGPoint(
                                    x: rawStart.x + (end.x - rawStart.x) * snapWeight,
                                    y: rawStart.y + (end.y - rawStart.y) * snapWeight
                                )
                                let visuallyAligned = store.isOptimal || pixelDistance < 16

                                ZStack {
                                    TargetAnchorRing(color: activeColor.opacity(guideOpacity), isOptimal: visuallyAligned)
                                        .scaleEffect(visuallyAligned ? 0.92 : (store.isTargetLocked ? 1.0 : 0.92))
                                        .animation(.spring(response: 0.24, dampingFraction: 0.78), value: visuallyAligned)

                                    if store.autoShutterProgress > 0.02 {
                                        Circle()
                                            .trim(from: 0, to: CGFloat(store.autoShutterProgress))
                                            .stroke(optimalColor, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                                            .rotationEffect(.degrees(-90))
                                            .frame(width: 44, height: 44)
                                    }
                                }
                                .position(end)

                                Circle()
                                    .fill((visuallyAligned ? optimalColor : activeColor).opacity(guideOpacity))
                                    .frame(width: visuallyAligned ? 8 : (store.isTargetLocked ? 7 : 5.5), height: visuallyAligned ? 8 : (store.isTargetLocked ? 7 : 5.5))
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(store.isTargetLocked ? 0.94 : 0.72), lineWidth: 1.1)
                                    )
                                    .shadow(color: (visuallyAligned ? optimalColor : activeColor).opacity(store.isTargetLocked ? 0.75 : 0.45), radius: visuallyAligned ? 7 : 4)
                                    .position(start)
                                    .animation(.easeOut(duration: 0.16), value: visuallyAligned)

                                if !visuallyAligned && pixelDistance > 26 {
                                    AlignmentArrowShape(start: start, end: end)
                                        .stroke(
                                            activeColor.opacity(store.isTargetLocked ? 0.88 : 0.56),
                                            style: StrokeStyle(
                                                lineWidth: store.isTargetLocked ? 1.8 : 1.35,
                                                lineCap: .round,
                                                lineJoin: .round,
                                                dash: store.isTargetLocked ? [] : [5, 4]
                                            )
                                        )
                                        .shadow(color: activeColor.opacity(store.isTargetLocked ? 0.35 : 0.16), radius: 3.5, x: 0, y: 0)
                                }
                            }
                        }
                    }
                }

                // 3. 6 大经典画幅光学遮幅（3:2 / 16:9 / 1:1 / 65:24 XPan / 2.39:1）
                if let ratio = aspectRatioMode.targetRatio {
                    CinemaLetterboxOverlay(ratio: ratio, label: aspectRatioMode.badgeSubtitle)
                        .allowsHitTesting(false)
                }

                // 4. 点击对焦反馈框（精密湖蓝四角光圈）
                if let focusPt = focusIndicatorPoint {
                    ZStack {
                        SubjectCornerBox(color: GSTheme.lakeMist, isOptimal: true)
                            .frame(width: 64, height: 64)
                        Circle()
                            .fill(GSTheme.lakeMist)
                            .frame(width: 4.5, height: 4.5)
                            .shadow(color: GSTheme.lakeMist.opacity(0.9), radius: 4)
                    }
                    .position(focusPt)
                    .transition(.scale(scale: 1.28).combined(with: .opacity))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 世界大师专属几何骨架 + 7 大现代构图动态矢量辅助线

private struct ModernCompositionGridView: View {
    let geometry: MasterOverlayGeometry
    let rule: CompositionRule
    let spiralOrientation: SpiralOrientation
    let gazeDirection: GazeDirection
    let isOptimal: Bool
    let accentColor: Color

    var body: some View {
        Canvas { context, size in
            let baseLine = Color.white.opacity(0.24)
            let highlightLine = accentColor.opacity(isOptimal ? 0.62 : 0.45)

            switch geometry {
            case .standard(let stdRule):
                drawStandardRule(stdRule == .auto ? rule : stdRule, context: &context, size: size, highlight: highlightLine, base: baseLine)

            case .horizonSplit(let ratio, let upperLabel, let lowerLabel):
                drawHorizonSplit(context: &context, size: size, ratio: ratio, upperLabel: upperLabel, lowerLabel: lowerLabel, accent: highlightLine, base: baseLine)

            case .goldenTriangle:
                drawGoldenTriangle(context: &context, size: size, accent: highlightLine, base: baseLine)

            case .dynamicDiagonalSlash:
                drawDynamicDiagonalSlash(context: &context, size: size, accent: highlightLine, base: baseLine)

            case .centerAxisStrict:
                drawCenterAxisStrict(context: &context, size: size, accent: highlightLine, base: baseLine)

            case .layeredForeground:
                drawLayeredForeground(context: &context, size: size, accent: highlightLine, base: baseLine)

            case .eyeLevelBand(let yRatio):
                drawEyeLevelBand(context: &context, size: size, yRatio: yRatio, accent: highlightLine, base: baseLine)

            case .architecturalGrid:
                drawArchitecturalGrid(context: &context, size: size, accent: highlightLine, base: baseLine)
            }
        }
    }

    private func drawStandardRule(
        _ targetRule: CompositionRule,
        context: inout GraphicsContext,
        size: CGSize,
        highlight: Color,
        base: Color
    ) {
        switch targetRule {
        case .goldenSpiral, .auto:
            drawGoldenSpiral(context: &context, size: size, orientation: spiralOrientation, lineColor: highlight, gridColor: base)
        case .negativeSpace:
            drawNegativeSpaceGuide(context: &context, size: size, gaze: gazeDirection, accent: highlight, base: base)
        case .frameInFrame:
            drawFrameInFrameGuide(context: &context, size: size, accent: highlight, base: base)
        case .diagonal:
            drawDiagonalGuide(context: &context, size: size, accent: highlight, base: base)
        case .symmetry:
            drawSymmetryGuide(context: &context, size: size, accent: highlight, base: base)
        case .leadingLines:
            drawLeadingLinesGuide(context: &context, size: size, accent: highlight, base: base)
        case .ruleOfThirds:
            drawRuleOfThirds(context: &context, size: size, lineColor: base)
        }
    }

    /// 杉本博司 50% / 透纳 76% / 郎静山 66% 定制地平线分割骨架
    private func drawHorizonSplit(
        context: inout GraphicsContext,
        size: CGSize,
        ratio: CGFloat,
        upperLabel: String,
        lowerLabel: String,
        accent: Color,
        base: Color
    ) {
        let y = size.height * ratio
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y))
        line.addLine(to: CGPoint(x: size.width, y: y))
        context.stroke(line, with: .color(accent), style: StrokeStyle(lineWidth: 1.5, dash: [8, 5]))

        // 垂直黄金辅助线
        var vLine = Path()
        vLine.move(to: CGPoint(x: size.width * 0.5, y: 0))
        vLine.addLine(to: CGPoint(x: size.width * 0.5, y: size.height))
        context.stroke(vLine, with: .color(base.opacity(0.7)), lineWidth: 0.65)

        // 上下空间比例轻标注
        let upperText = Text(upperLabel).font(.system(size: 10, weight: .semibold)).foregroundColor(.white.opacity(0.62))
        let lowerText = Text(lowerLabel).font(.system(size: 10, weight: .semibold)).foregroundColor(.white.opacity(0.62))
        context.draw(upperText, at: CGPoint(x: size.width - 54, y: max(90, y - 16)))
        context.draw(lowerText, at: CGPoint(x: size.width - 54, y: min(size.height - 140, y + 16)))
    }

    /// 乔治·莫兰迪 / 古典静物黄金三角稳定构图
    private func drawGoldenTriangle(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        var diag = Path()
        diag.move(to: CGPoint(x: 0, y: size.height))
        diag.addLine(to: CGPoint(x: size.width, y: 0))
        context.stroke(diag, with: .color(base), lineWidth: 0.85)

        // 中心稳定等腰黄金三角形
        let apex = CGPoint(x: size.width * 0.5, y: size.height * 0.24)
        let leftBase = CGPoint(x: size.width * 0.14, y: size.height * 0.74)
        let rightBase = CGPoint(x: size.width * 0.86, y: size.height * 0.74)

        var tri = Path()
        tri.move(to: apex)
        tri.addLine(to: leftBase)
        tri.addLine(to: rightBase)
        tri.closeSubpath()
        context.stroke(tri, with: .color(accent), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
        context.fill(tri, with: .color(accent.opacity(0.05)))
    }

    /// 何藩戏剧光影斜切与画中框景
    private func drawDynamicDiagonalSlash(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        // 戏剧斜切光束带
        var beam = Path()
        beam.move(to: CGPoint(x: size.width * 0.62, y: 0))
        beam.addLine(to: CGPoint(x: size.width, y: 0))
        beam.addLine(to: CGPoint(x: size.width * 0.42, y: size.height))
        beam.addLine(to: CGPoint(x: 0, y: size.height))
        beam.closeSubpath()
        context.fill(beam, with: .color(accent.opacity(0.07)))

        var slash = Path()
        slash.move(to: CGPoint(x: size.width * 0.62, y: 0))
        slash.addLine(to: CGPoint(x: 0, y: size.height))
        slash.move(to: CGPoint(x: size.width, y: 0))
        slash.addLine(to: CGPoint(x: size.width * 0.42, y: size.height))
        context.stroke(slash, with: .color(accent), style: StrokeStyle(lineWidth: 1.2, dash: [7, 4]))

        drawFrameInFrameGuide(context: &context, size: size, accent: base, base: base)
    }

    /// 韦斯·安德森 / 瑞士俯拍绝对中轴强迫症双轴靶心
    private func drawCenterAxisStrict(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        let cx = size.width * 0.5
        let cy = size.height * 0.5

        var axes = Path()
        axes.move(to: CGPoint(x: cx, y: 0)); axes.addLine(to: CGPoint(x: cx, y: size.height))
        axes.move(to: CGPoint(x: 0, y: cy)); axes.addLine(to: CGPoint(x: size.width, y: cy))
        context.stroke(axes, with: .color(accent), lineWidth: 1.3)

        // 对称等距侧翼参考线
        var wings = Path()
        for offset in [0.22, 0.78] as [CGFloat] {
            wings.move(to: CGPoint(x: size.width * offset, y: 0))
            wings.addLine(to: CGPoint(x: size.width * offset, y: size.height))
        }
        context.stroke(wings, with: .color(base), style: StrokeStyle(lineWidth: 0.75, dash: [4, 5]))

        let r1 = min(size.width, size.height) * 0.14
        let r2 = min(size.width, size.height) * 0.28
        context.stroke(Path(ellipseIn: CGRect(x: cx - r1, y: cy - r1, width: r1 * 2, height: r1 * 2)), with: .color(accent), lineWidth: 1.2)
        context.stroke(Path(ellipseIn: CGRect(x: cx - r2, y: cy - r2, width: r2 * 2, height: r2 * 2)), with: .color(base), style: StrokeStyle(lineWidth: 0.75, dash: [5, 5]))
    }

    /// 安塞尔·亚当斯 / 索尔·莱特三层纵深分区（远景-中景-前景）
    private func drawLayeredForeground(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        let y1 = size.height * 0.34
        let y2 = size.height * 0.68

        var layers = Path()
        layers.move(to: CGPoint(x: 0, y: y1)); layers.addLine(to: CGPoint(x: size.width, y: y1))
        layers.move(to: CGPoint(x: 0, y: y2)); layers.addLine(to: CGPoint(x: size.width, y: y2))
        context.stroke(layers, with: .color(accent), style: StrokeStyle(lineWidth: 1.15, dash: [7, 5]))

        // 底部前景锚定阴影提示区
        let fgRect = CGRect(x: 0, y: y2, width: size.width, height: size.height - y2)
        context.fill(Path(fgRect), with: .color(accent.opacity(0.05)))

        let t1 = Text("远景 / 天空").font(.system(size: 9.5, weight: .semibold)).foregroundColor(.white.opacity(0.55))
        let t2 = Text("中景主体").font(.system(size: 9.5, weight: .semibold)).foregroundColor(.white.opacity(0.65))
        let t3 = Text("前景锚点 / 遮挡").font(.system(size: 9.5, weight: .semibold)).foregroundColor(.white.opacity(0.55))
        context.draw(t1, at: CGPoint(x: 48, y: y1 - 14))
        context.draw(t2, at: CGPoint(x: 44, y: (y1 + y2) * 0.5))
        context.draw(t3, at: CGPoint(x: 56, y: y2 + 14))
    }

    /// 岩合光昭 / 国家地理动物齐眼平视带
    private func drawEyeLevelBand(context: inout GraphicsContext, size: CGSize, yRatio: CGFloat, accent: Color, base: Color) {
        let bandCenterY = size.height * yRatio
        let bandH: CGFloat = size.height * 0.14
        let bandRect = CGRect(x: 0, y: bandCenterY - bandH / 2, width: size.width, height: bandH)
        context.fill(Path(bandRect), with: .color(accent.opacity(0.07)))

        var lines = Path()
        lines.move(to: CGPoint(x: 0, y: bandCenterY)); lines.addLine(to: CGPoint(x: size.width, y: bandCenterY))
        context.stroke(lines, with: .color(accent), style: StrokeStyle(lineWidth: 1.3, dash: [6, 4]))

        var thirds = Path()
        for rx in [1.0 / 3.0, 2.0 / 3.0] as [CGFloat] {
            thirds.move(to: CGPoint(x: size.width * rx, y: 0))
            thirds.addLine(to: CGPoint(x: size.width * rx, y: size.height))
        }
        context.stroke(thirds, with: .color(base), lineWidth: 0.7)

        let label = Text("齐眼平视线").font(.system(size: 10, weight: .semibold)).foregroundColor(.white.opacity(0.65))
        context.draw(label, at: CGPoint(x: size.width - 42, y: bandCenterY - 12))
    }

    /// 格尔斯基 / 包豪斯建筑平行秩序网格
    private func drawArchitecturalGrid(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        var grid = Path()
        for i in 1...3 {
            let x = size.width * CGFloat(i) / 4.0
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        for j in 1...4 {
            let y = size.height * CGFloat(j) / 5.0
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(grid, with: .color(base), lineWidth: 0.75)

        // 中央垂直基准线高亮
        var centerV = Path()
        centerV.move(to: CGPoint(x: size.width * 0.5, y: 0))
        centerV.addLine(to: CGPoint(x: size.width * 0.5, y: size.height))
        context.stroke(centerV, with: .color(accent), lineWidth: 1.2)
    }

    private func drawRuleOfThirds(context: inout GraphicsContext, size: CGSize, lineColor: Color) {
        var path = Path()
        for i in 1...2 {
            let x = size.width * CGFloat(i) / 3.0
            let y = size.height * CGFloat(i) / 3.0
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(path, with: .color(lineColor), lineWidth: 0.75)

        let dotColor = Color.white.opacity(0.45)
        for ix in 1...2 {
            for iy in 1...2 {
                let pt = CGPoint(x: size.width * CGFloat(ix) / 3.0, y: size.height * CGFloat(iy) / 3.0)
                context.fill(Path(ellipseIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)), with: .color(dotColor))
            }
        }
    }

    /// 黄金分割斐波那契螺线（4 象限自动镜像翻转）
    private func drawGoldenSpiral(
        context: inout GraphicsContext,
        size: CGSize,
        orientation: SpiralOrientation,
        lineColor: Color,
        gridColor: Color
    ) {
        let phi: CGFloat = 0.6180339887
        let invPhi: CGFloat = 1.0 - phi

        // 绘制细微黄金分割辅助线
        var grid = Path()
        for gx in [invPhi, phi] {
            grid.move(to: CGPoint(x: size.width * gx, y: 0))
            grid.addLine(to: CGPoint(x: size.width * gx, y: size.height))
        }
        for gy in [invPhi, phi] {
            grid.move(to: CGPoint(x: 0, y: size.height * gy))
            grid.addLine(to: CGPoint(x: size.width, y: size.height * gy))
        }
        context.stroke(grid, with: .color(gridColor.opacity(0.65)), lineWidth: 0.6)

        // 在标准单位矩形内生成对数黄金螺线采样点，再映射到目标象限
        let eye = orientation.focalPoint
        let flipX: CGFloat = (orientation == .topLeft || orientation == .bottomLeft) ? -1 : 1
        let flipY: CGFloat = (orientation == .bottomLeft || orientation == .bottomRight) ? -1 : 1

        var spiral = Path()
        let steps = 96
        let maxTheta: CGFloat = 3.25 * .pi
        let b: CGFloat = 0.3063489 // 黄金螺线增长率 (ln(phi) / (pi/2))

        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let theta = t * maxTheta
            let r = 0.012 * exp(b * theta)
            let nx = eye.x + flipX * r * cos(theta) * 1.12
            let ny = eye.y + flipY * r * sin(theta) * 0.85
            let pt = CGPoint(x: nx * size.width, y: ny * size.height)
            if i == 0 {
                spiral.move(to: pt)
            } else {
                spiral.addLine(to: pt)
            }
        }
        context.stroke(spiral, with: .color(lineColor), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
    }

    /// 视线留白 / 负空间极简呼吸区
    private func drawNegativeSpaceGuide(
        context: inout GraphicsContext,
        size: CGSize,
        gaze: GazeDirection,
        accent: Color,
        base: Color
    ) {
        let leaveRight = (gaze != .left)
        let splitX = size.width * (leaveRight ? 0.38 : 0.62)

        // 留白呼吸区轻盈底色
        let breathRect = leaveRight
            ? CGRect(x: splitX, y: 0, width: size.width - splitX, height: size.height)
            : CGRect(x: 0, y: 0, width: splitX, height: size.height)
        context.fill(Path(breathRect), with: .color(accent.opacity(0.06)))

        // 黄金留白分割线
        var divider = Path()
        divider.move(to: CGPoint(x: splitX, y: 0))
        divider.addLine(to: CGPoint(x: splitX, y: size.height))
        context.stroke(divider, with: .color(accent.opacity(0.6)), style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))

        // 水平视线参考线
        var horizonLine = Path()
        let eyeY = size.height * 0.38
        horizonLine.move(to: CGPoint(x: 0, y: eyeY))
        horizonLine.addLine(to: CGPoint(x: size.width, y: eyeY))
        context.stroke(horizonLine, with: .color(base), lineWidth: 0.7)
    }

    /// 框式构图画中画内嵌引导框
    private func drawFrameInFrameGuide(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        let insetW = size.width * 0.14
        let insetH = size.height * 0.18
        let innerRect = CGRect(x: insetW, y: insetH, width: size.width - insetW * 2, height: size.height - insetH * 2)
        context.stroke(
            Path(roundedRect: innerRect, cornerRadius: 8),
            with: .color(accent.opacity(0.55)),
            style: StrokeStyle(lineWidth: 1.2, dash: [7, 5])
        )
        // 四角连接线增强纵深画框感
        var corners = Path()
        corners.move(to: .zero); corners.addLine(to: CGPoint(x: innerRect.minX, y: innerRect.minY))
        corners.move(to: CGPoint(x: size.width, y: 0)); corners.addLine(to: CGPoint(x: innerRect.maxX, y: innerRect.minY))
        corners.move(to: CGPoint(x: 0, y: size.height)); corners.addLine(to: CGPoint(x: innerRect.minX, y: innerRect.maxY))
        corners.move(to: CGPoint(x: size.width, y: size.height)); corners.addLine(to: CGPoint(x: innerRect.maxX, y: innerRect.maxY))
        context.stroke(corners, with: .color(base), lineWidth: 0.65)
    }

    /// 对角线动感张力构图
    private func drawDiagonalGuide(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        var diag = Path()
        diag.move(to: .zero)
        diag.addLine(to: CGPoint(x: size.width, y: size.height))
        diag.move(to: CGPoint(x: size.width, y: 0))
        diag.addLine(to: CGPoint(x: 0, y: size.height))
        context.stroke(diag, with: .color(accent.opacity(0.55)), lineWidth: 1.1)

        // 巴洛克黄金交点辅助线
        var sub = Path()
        sub.move(to: CGPoint(x: 0, y: size.height * 0.667))
        sub.addLine(to: CGPoint(x: size.width * 0.667, y: 0))
        sub.move(to: CGPoint(x: size.width * 0.333, y: size.height))
        sub.addLine(to: CGPoint(x: size.width, y: size.height * 0.333))
        context.stroke(sub, with: .color(base), style: StrokeStyle(lineWidth: 0.7, dash: [5, 5]))
    }

    /// 对称倒影双轴线
    private func drawSymmetryGuide(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        var axes = Path()
        axes.move(to: CGPoint(x: size.width / 2, y: 0))
        axes.addLine(to: CGPoint(x: size.width / 2, y: size.height))
        axes.move(to: CGPoint(x: 0, y: size.height / 2))
        axes.addLine(to: CGPoint(x: size.width, y: size.height / 2))
        context.stroke(axes, with: .color(accent.opacity(0.7)), lineWidth: 1.2)

        // 对称参考内圈
        let r = min(size.width, size.height) * 0.22
        let circleRect = CGRect(x: size.width / 2 - r, y: size.height / 2 - r, width: r * 2, height: r * 2)
        context.stroke(Path(ellipseIn: circleRect), with: .color(base), style: StrokeStyle(lineWidth: 0.75, dash: [4, 4]))
    }

    /// 引导线透视汇聚构图
    private func drawLeadingLinesGuide(context: inout GraphicsContext, size: CGSize, accent: Color, base: Color) {
        let vp = CGPoint(x: size.width * 0.5, y: size.height * 0.382)
        var rays = Path()
        let starts: [CGPoint] = [
            CGPoint(x: 0, y: size.height),
            CGPoint(x: size.width, y: size.height),
            CGPoint(x: 0, y: size.height * 0.72),
            CGPoint(x: size.width, y: size.height * 0.72),
            CGPoint(x: 0, y: 0),
            CGPoint(x: size.width, y: 0)
        ]
        for s in starts {
            rays.move(to: s)
            rays.addLine(to: vp)
        }
        context.stroke(rays, with: .color(accent.opacity(0.5)), style: StrokeStyle(lineWidth: 1.0, dash: [7, 5]))

        var horizon = Path()
        horizon.move(to: CGPoint(x: 0, y: vp.y))
        horizon.addLine(to: CGPoint(x: size.width, y: vp.y))
        context.stroke(horizon, with: .color(base), lineWidth: 0.7)
    }
}

// MARK: - 边缘杂物穿帮红光警示条

private struct ClutterEdgeWarningView: View {
    let edges: [ClutterEdge]
    let warningColor: Color

    var body: some View {
        ZStack {
            if edges.contains(.left) {
                HStack {
                    LinearGradient(
                        colors: [warningColor.opacity(0.55), warningColor.opacity(0.0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 24)
                    Spacer()
                }
            }
            if edges.contains(.right) {
                HStack {
                    Spacer()
                    LinearGradient(
                        colors: [warningColor.opacity(0.0), warningColor.opacity(0.55)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 24)
                }
            }
            if edges.contains(.top) {
                VStack {
                    LinearGradient(
                        colors: [warningColor.opacity(0.45), warningColor.opacity(0.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 22)
                    Spacer()
                }
            }
            if edges.contains(.bottom) {
                VStack {
                    Spacer()
                    LinearGradient(
                        colors: [warningColor.opacity(0.0), warningColor.opacity(0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 22)
                }
            }
        }
    }
}

// MARK: - 电影感宽画幅遮幅（16:9 / 2.35:1）

private struct CinemaLetterboxOverlay: View {
    let ratio: CGFloat
    let label: String

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let frameHeight = min(h, w / ratio)
            let barHeight = max(0, (h - frameHeight) / 2.0)

            VStack(spacing: 0) {
                GSTheme.obsidianCanvas.opacity(0.84)
                    .frame(height: barHeight)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(GSTheme.lakeMist.opacity(0.36))
                            .frame(height: 0.65)
                    }

                Spacer()
                    .frame(height: frameHeight)
                    .overlay(alignment: .bottomTrailing) {
                        Text(label)
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(GSTheme.lakeMist.opacity(0.88))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .gsLiquidGlassCapsule(tintOpacity: 0.45, shadowRadius: 6)
                            .padding(10)
                    }

                GSTheme.obsidianCanvas.opacity(0.84)
                    .frame(height: barHeight)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(GSTheme.lakeMist.opacity(0.36))
                            .frame(height: 0.65)
                    }
            }
        }
    }
}

// MARK: - 四角主体追踪框

private struct SubjectCornerBox: View {
    let color: Color
    let isOptimal: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let len = min(22, min(w, h) * 0.24)

            Path { path in
                path.move(to: CGPoint(x: 0, y: len))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: len, y: 0))

                path.move(to: CGPoint(x: w - len, y: 0))
                path.addLine(to: CGPoint(x: w, y: 0))
                path.addLine(to: CGPoint(x: w, y: len))

                path.move(to: CGPoint(x: w, y: h - len))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: w - len, y: h))

                path.move(to: CGPoint(x: len, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.addLine(to: CGPoint(x: 0, y: h - len))
            }
            .stroke(
                color.opacity(isOptimal ? 0.92 : 0.72),
                style: StrokeStyle(lineWidth: isOptimal ? 1.8 : 1.35, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: color.opacity(0.35), radius: 3)
        }
    }
}

// MARK: - 极简光学目标锚点圆环

private struct TargetAnchorRing: View {
    let color: Color
    let isOptimal: Bool

    var body: some View {
        ZStack {
            // 外侧液态湖光呼吸细环
            Circle()
                .stroke(
                    color.opacity(isOptimal ? 0.96 : 0.72),
                    style: StrokeStyle(lineWidth: isOptimal ? 1.8 : 1.15)
                )
                .frame(width: isOptimal ? 24 : 29, height: isOptimal ? 24 : 29)

            // 极细十字准星刻度
            Circle()
                .stroke(
                    Color.white.opacity(isOptimal ? 0.42 : 0.22),
                    style: StrokeStyle(lineWidth: 0.7, dash: [2, 4])
                )
                .frame(width: isOptimal ? 32 : 36, height: isOptimal ? 32 : 36)

            Circle()
                .fill(color.opacity(isOptimal ? 0.22 : 0.08))
                .frame(width: isOptimal ? 24 : 29, height: isOptimal ? 24 : 29)

            Circle()
                .fill(Color.white.opacity(0.96))
                .frame(width: 4, height: 4)
        }
        .shadow(color: color.opacity(isOptimal ? 0.72 : 0.35), radius: isOptimal ? 9 : 4)
    }
}

// MARK: - 动态指引箭头

private struct AlignmentArrowShape: Shape {
    let start: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let dx = end.x - start.x
        let dy = end.y - start.y
        let dist = hypot(dx, dy)
        guard dist > 22 else { return path }

        let ux = dx / dist
        let uy = dy / dist
        let trimmedStart = CGPoint(x: start.x + ux * 10, y: start.y + uy * 10)
        let trimmedEnd = CGPoint(x: end.x - ux * 18, y: end.y - uy * 18)

        path.move(to: trimmedStart)
        path.addLine(to: trimmedEnd)

        let headLength: CGFloat = 11
        let headAngle: CGFloat = .pi / 6
        let angle = atan2(uy, ux)

        let leftWing = CGPoint(
            x: trimmedEnd.x - headLength * cos(angle - headAngle),
            y: trimmedEnd.y - headLength * sin(angle - headAngle)
        )
        let rightWing = CGPoint(
            x: trimmedEnd.x - headLength * cos(angle + headAngle),
            y: trimmedEnd.y - headLength * sin(angle + headAngle)
        )

        path.move(to: leftWing)
        path.addLine(to: trimmedEnd)
        path.addLine(to: rightWing)

        return path
    }
}

// MARK: - 水平仪

private struct HorizonIndicatorView: View {
    let horizon: HorizonStatus
    let optimalColor: Color
    let accentColor: Color

    var body: some View {
        let color = horizon.isLevel ? optimalColor : accentColor

        if horizon.isTopDown {
            ZStack {
                CrosshairIcon()
                    .stroke(Color.white.opacity(0.5), lineWidth: 1.4)
                    .frame(width: 26, height: 26)

                CrosshairIcon()
                    .stroke(color, lineWidth: 2.0)
                    .frame(width: 26, height: 26)
                    .offset(
                        x: horizon.topDownOffset.x * 28,
                        y: horizon.topDownOffset.y * 28
                    )
                    .animation(.easeOut(duration: 0.1), value: horizon.topDownOffset)
            }
        } else {
            ZStack {
                HStack(spacing: 74) {
                    Rectangle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 14, height: 1.5)
                    Rectangle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 14, height: 1.5)
                }

                Rectangle()
                    .fill(color)
                    .frame(width: horizon.isLevel ? 86 : 64, height: horizon.isLevel ? 2.0 : 1.6)
                    .rotationEffect(.degrees(-horizon.rollDegrees))
                    .shadow(color: .black.opacity(0.45), radius: 2)
                    .animation(.easeOut(duration: 0.08), value: horizon.rollDegrees)

                if !horizon.isLevel && abs(horizon.rollDegrees) < 28 {
                    Text(String(format: "%.1f°", abs(horizon.rollDegrees)))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.84))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Color.black.opacity(0.42), in: Capsule())
                        .offset(y: -16)
                }
            }
            .rotationEffect(.degrees(horizon.orientation.uiRotationDegrees))
            .animation(.spring(response: 0.34, dampingFraction: 0.82), value: horizon.orientation)
            .opacity(abs(horizon.rollDegrees) < 28 ? 0.9 : 0.0)
        }
    }
}

private struct CrosshairIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
