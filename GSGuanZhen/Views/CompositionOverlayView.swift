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

/// GS 观帧 / GS Frame v8.1 120Hz 液态玻璃像素级精准引导层
/// 已全面取消黄金分割线/九宫格等静态构图线，仅保留 0.1° 水平仪 + AI 主体追踪角标与目标引导点/箭头，画面纯净通透
struct CompositionOverlayView: View {
    @ObservedObject var store: TrackingOverlayStore
    let aspectRatioMode: AspectRatioMode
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

            ZStack {
                // 1. 冰芯 2.0 超轻 GPU Canvas 动态引导层（彻底取消 120Hz SwiftUI 整树重绘与高频高斯模糊，发热量直降！）
                if isAIEnabled {
                    let targetFPS = min(60.0, max(24.0, ThermalPerformanceGovernor.shared.currentPolicySnapshot.overlayTargetFPS))
                    let shouldTick = (store.subjectRect != nil || store.subjectAnchor != nil || abs(store.horizon.rollDegrees) > 0.08 || store.horizon.isTopDown)
                    TimelineView(.animation(minimumInterval: 1.0 / targetFPS, paused: !shouldTick)) { _ in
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
                            }

                            // 单 Pass GPU Canvas：零视图树 Diff，一次性绘制框景框 / 0.1° 水平仪 / 四角主体框 / 目标圆环 / 指引箭头
                            Canvas { ctx, canvasSize in
                                let isLocked = store.isTargetLocked
                                let isOpt = store.isOptimal
                                let strokeAccent = isOpt ? optimalColor : guideAccent

                                // 1a. 框式构图外框
                                if store.appliedRule == .frameInFrame, let box = display.framingBox {
                                    let r = screenRect(box, in: canvasSize)
                                    let clamped = CGRect(
                                        x: r.midX - max(60, r.width) * 0.5,
                                        y: r.midY - max(60, r.height) * 0.5,
                                        width: max(60, r.width),
                                        height: max(60, r.height)
                                    )
                                    let p = Path(roundedRect: clamped, cornerRadius: 6)
                                    ctx.stroke(p, with: .color(strokeAccent.opacity(0.72)), style: StrokeStyle(lineWidth: 1.3, dash: [7, 5]))
                                }

                                // 1b. 0.1° 水平仪（支持俯拍双十字 & 系统原生横竖屏零双重旋转）
                                let hStatus = display.horizon
                                let cx = canvasSize.width * 0.5
                                let cy = canvasSize.height * 0.5
                                let hColor = hStatus.isLevel ? optimalColor : guideAccent
                                if hStatus.isTopDown {
                                    var refCross = Path()
                                    refCross.move(to: CGPoint(x: cx, y: cy - 13))
                                    refCross.addLine(to: CGPoint(x: cx, y: cy + 13))
                                    refCross.move(to: CGPoint(x: cx - 13, y: cy))
                                    refCross.addLine(to: CGPoint(x: cx + 13, y: cy))
                                    ctx.stroke(refCross, with: .color(.white.opacity(0.45)), lineWidth: 1.3)

                                    let ox = cx + hStatus.topDownOffset.x * 28
                                    let oy = cy + hStatus.topDownOffset.y * 28
                                    var liveCross = Path()
                                    liveCross.move(to: CGPoint(x: ox, y: oy - 13))
                                    liveCross.addLine(to: CGPoint(x: ox, y: oy + 13))
                                    liveCross.move(to: CGPoint(x: ox - 13, y: oy))
                                    liveCross.addLine(to: CGPoint(x: ox + 13, y: oy))
                                    ctx.stroke(liveCross, with: .color(hColor), lineWidth: 2.0)
                                } else if abs(hStatus.rollDegrees) < 28 {
                                    // 两侧固定参考刻度
                                    var ticks = Path()
                                    ticks.move(to: CGPoint(x: cx - 51, y: cy))
                                    ticks.addLine(to: CGPoint(x: cx - 37, y: cy))
                                    ticks.move(to: CGPoint(x: cx + 37, y: cy))
                                    ticks.addLine(to: CGPoint(x: cx + 51, y: cy))
                                    ctx.stroke(ticks, with: .color(.white.opacity(0.45)), lineWidth: 1.4)

                                    // 倾角旋转主水平线
                                    let rad = CGFloat(-hStatus.rollDegrees * .pi / 180.0)
                                    let halfLen: CGFloat = hStatus.isLevel ? 43 : 32
                                    let dx = cos(rad) * halfLen
                                    let dy = sin(rad) * halfLen
                                    var line = Path()
                                    line.move(to: CGPoint(x: cx - dx, y: cy - dy))
                                    line.addLine(to: CGPoint(x: cx + dx, y: cy + dy))
                                    ctx.stroke(line, with: .color(hColor.opacity(0.94)), style: StrokeStyle(lineWidth: hStatus.isLevel ? 2.1 : 1.6, lineCap: .round))
                                }

                                // 1c. 主体追踪四角光学框
                                if let rect = display.subjectRect {
                                    let fr = screenRect(rect, in: canvasSize)
                                    let bw = max(36, fr.width)
                                    let bh = max(36, fr.height)
                                    let minX = fr.midX - bw * 0.5
                                    let minY = fr.midY - bh * 0.5
                                    let maxX = minX + bw
                                    let maxY = minY + bh
                                    let len = min(22, min(bw, bh) * 0.24)
                                    var corners = Path()
                                    corners.move(to: CGPoint(x: minX, y: minY + len))
                                    corners.addLine(to: CGPoint(x: minX, y: minY))
                                    corners.addLine(to: CGPoint(x: minX + len, y: minY))
                                    corners.move(to: CGPoint(x: maxX - len, y: minY))
                                    corners.addLine(to: CGPoint(x: maxX, y: minY))
                                    corners.addLine(to: CGPoint(x: maxX, y: minY + len))
                                    corners.move(to: CGPoint(x: maxX, y: maxY - len))
                                    corners.addLine(to: CGPoint(x: maxX, y: maxY))
                                    corners.addLine(to: CGPoint(x: maxX - len, y: maxY))
                                    corners.move(to: CGPoint(x: minX + len, y: maxY))
                                    corners.addLine(to: CGPoint(x: minX, y: maxY))
                                    corners.addLine(to: CGPoint(x: minX, y: maxY - len))
                                    let boxOp: Double = isLocked ? 0.96 : 0.65
                                    ctx.stroke(
                                        corners,
                                        with: .color(strokeAccent.opacity(boxOp)),
                                        style: StrokeStyle(lineWidth: (isOpt && isLocked) ? 1.9 : 1.4, lineCap: .round, lineJoin: .round)
                                    )
                                }

                                // 1d. 目标锚点圆环 + 磁吸光点 + 动态指引箭头
                                if let subjectPt = display.subjectAnchor,
                                   let targetPt = display.targetAnchor {
                                    let rawStart = screenPoint(subjectPt, in: canvasSize)
                                    let end = screenPoint(targetPt, in: canvasSize)
                                    let pixelDistance = hypot(end.x - rawStart.x, end.y - rawStart.y)
                                    let guideOp: Double = isLocked ? 0.96 : 0.68
                                    let isNearSnap = pixelDistance < 22
                                    let snapWeight: CGFloat = isNearSnap ? max(0, (1.0 - pixelDistance / 22.0) * 0.45) : 0
                                    let start = CGPoint(
                                        x: rawStart.x + (end.x - rawStart.x) * snapWeight,
                                        y: rawStart.y + (end.y - rawStart.y) * snapWeight
                                    )
                                    let visuallyAligned = isOpt || pixelDistance < 16

                                    // 目标外环 & 内填 & 中心白点
                                    let ringR: CGFloat = visuallyAligned ? 12 : 14.5
                                    let ringRect = CGRect(x: end.x - ringR, y: end.y - ringR, width: ringR * 2, height: ringR * 2)
                                    ctx.fill(Path(ellipseIn: ringRect), with: .color(strokeAccent.opacity(visuallyAligned ? 0.20 : 0.08)))
                                    ctx.stroke(Path(ellipseIn: ringRect), with: .color(strokeAccent.opacity(guideOp)), lineWidth: visuallyAligned ? 1.8 : 1.2)
                                    ctx.fill(Path(ellipseIn: CGRect(x: end.x - 2, y: end.y - 2, width: 4, height: 4)), with: .color(.white.opacity(0.95)))

                                    // 自动快门充能环
                                    if store.autoShutterProgress > 0.02 {
                                        var arc = Path()
                                        arc.addArc(
                                            center: end,
                                            radius: 22,
                                            startAngle: .degrees(-90),
                                            endAngle: .degrees(-90 + 360 * store.autoShutterProgress),
                                            clockwise: false
                                        )
                                        ctx.stroke(arc, with: .color(optimalColor), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                    }

                                    // 主体圆点
                                    let dotR: CGFloat = visuallyAligned ? 4.0 : (isLocked ? 3.5 : 2.8)
                                    let dotRect = CGRect(x: start.x - dotR, y: start.y - dotR, width: dotR * 2, height: dotR * 2)
                                    ctx.fill(Path(ellipseIn: dotRect), with: .color((visuallyAligned ? optimalColor : strokeAccent).opacity(guideOp)))
                                    ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white.opacity(isLocked ? 0.92 : 0.72)), lineWidth: 1.0)

                                    // 动态指引箭头
                                    if !visuallyAligned && pixelDistance > 26 {
                                        let dx = end.x - start.x
                                        let dy = end.y - start.y
                                        let ux = dx / pixelDistance
                                        let uy = dy / pixelDistance
                                        let tStart = CGPoint(x: start.x + ux * 10, y: start.y + uy * 10)
                                        let tEnd = CGPoint(x: end.x - ux * 18, y: end.y - uy * 18)
                                        let angle = atan2(uy, ux)
                                        let headLen: CGFloat = 11
                                        let headAng: CGFloat = .pi / 6
                                        var arrow = Path()
                                        arrow.move(to: tStart)
                                        arrow.addLine(to: tEnd)
                                        arrow.move(to: CGPoint(x: tEnd.x - headLen * cos(angle - headAng), y: tEnd.y - headLen * sin(angle - headAng)))
                                        arrow.addLine(to: tEnd)
                                        arrow.addLine(to: CGPoint(x: tEnd.x - headLen * cos(angle + headAng), y: tEnd.y - headLen * sin(angle + headAng)))
                                        ctx.stroke(
                                            arrow,
                                            with: .color(strokeAccent.opacity(isLocked ? 0.88 : 0.58)),
                                            style: StrokeStyle(lineWidth: isLocked ? 1.8 : 1.35, lineCap: .round, lineJoin: .round, dash: isLocked ? [] : [5, 4])
                                        )
                                    }
                                }
                            }

                            // 极轻量文本徽标（绝不使用实时高斯模糊 ultraThinMaterial，零 GPU 额外开销）
                            if !display.horizon.isTopDown && !display.horizon.isLevel && abs(display.horizon.rollDegrees) < 28 {
                                Text(String(format: "%.1f°", abs(display.horizon.rollDegrees)))
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.84))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Color.black.opacity(0.45), in: Capsule())
                                    .position(x: size.width * 0.5, y: size.height * 0.5 - 18)
                            }

                            if let rect = display.subjectRect {
                                let frameRect = screenRect(rect, in: size)
                                let displayTag = store.isTargetLocked ? store.lockedTargetLabel : store.subjectLabel
                                if let tagText = displayTag, !tagText.isEmpty {
                                    HStack(spacing: 3.5) {
                                        if store.isTargetLocked {
                                            Image(systemName: "lock.fill")
                                                .font(.system(size: 8, weight: .bold))
                                        } else {
                                            Circle()
                                                .fill(activeColor.opacity(0.9))
                                                .frame(width: 4, height: 4)
                                        }
                                        Text(tagText)
                                            .font(.system(size: 9.5, weight: store.isTargetLocked ? .bold : .medium))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(store.isTargetLocked ? GSTheme.deepInk : .white.opacity(0.90))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(
                                        Capsule().fill(store.isTargetLocked ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.black.opacity(0.55)))
                                    )
                                    .overlay(Capsule().stroke(Color.white.opacity(store.isTargetLocked ? 0.45 : 0.20), lineWidth: 0.6))
                                    .position(
                                        x: max(44, min(size.width - 44, frameRect.minX + 34)),
                                        y: max(22, frameRect.minY - 12)
                                    )
                                }
                            }
                        }
                    }
                }

                // 3. 6 大经典画幅横竖屏自适应 1:1 光学遮幅（自动支持上下 Letterbox 与左右 Pillarbox）
                let isLandscape = size.width > size.height
                if let ratio = aspectRatioMode.targetRatio(isLandscape: isLandscape) {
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

// MARK: - 横竖屏自适应电影画幅遮幅（自动支持上下 Letterbox 与左右 Pillarbox）

private struct CinemaLetterboxOverlay: View {
    let ratio: CGFloat
    let label: String

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let screenAspect = w / max(1, h)

            if screenAspect > ratio + 0.008 {
                // 左右优雅遮幅（如横屏 19.5:9 拍 16:9 / 3:2 / 1:1）
                let frameWidth = min(w, h * ratio)
                let sideWidth = max(0, (w - frameWidth) / 2.0)

                HStack(spacing: 0) {
                    GSTheme.obsidianCanvas.opacity(0.84)
                        .frame(width: sideWidth)
                        .overlay(alignment: .trailing) {
                            Rectangle()
                                .fill(GSTheme.lakeMist.opacity(0.36))
                                .frame(width: 0.65)
                        }

                    Spacer()
                        .frame(width: frameWidth)
                        .overlay(alignment: .bottomTrailing) {
                            Text(label)
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .tracking(1.1)
                                .foregroundColor(GSTheme.lakeMist.opacity(0.88))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.black.opacity(0.55), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.6))
                                .padding(10)
                        }

                    GSTheme.obsidianCanvas.opacity(0.84)
                        .frame(width: sideWidth)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(GSTheme.lakeMist.opacity(0.36))
                                .frame(width: 0.65)
                        }
                }
            } else if screenAspect < ratio - 0.008 {
                // 上下优雅遮幅（如竖屏拍 1:1 / 2.39:1 / 65:24，或横屏拍 2.39:1 / 65:24）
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
                                .background(Color.black.opacity(0.55), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.6))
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
