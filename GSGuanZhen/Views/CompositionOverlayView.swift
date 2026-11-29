import SwiftUI

/// 取景器实时 AI 构图引导层：辅助线 + 四角主体追踪框 + 目标锚点 + 动态对齐箭头 + 水平仪
struct CompositionOverlayView: View {
    let feedback: CompositionFeedback
    let isGridVisible: Bool
    let isAIEnabled: Bool
    let focusIndicatorPoint: CGPoint?

    private let optimalColor = Color(red: 0.22, green: 0.88, blue: 0.56)
    private let guideAccent = Color(red: 0.98, green: 0.84, blue: 0.35)

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let activeColor = feedback.isOptimal ? optimalColor : guideAccent

            ZStack {
                // 1. 构图辅助网格（三分法 / 中心十字）
                if isGridVisible {
                    CompositionGridView(rule: feedback.appliedRule)
                        .allowsHitTesting(false)
                }

                // 2. AI 实时引导可视化
                if isAIEnabled {
                    // 水平仪（常规水平线 / 俯拍双十字）
                    HorizonIndicatorView(
                        horizon: feedback.horizon,
                        optimalColor: optimalColor,
                        accentColor: guideAccent
                    )
                    .allowsHitTesting(false)

                    // 主体追踪四角框
                    if let rect = feedback.subjectRect {
                        let frameRect = CGRect(
                            x: rect.minX * size.width,
                            y: rect.minY * size.height,
                            width: rect.width * size.width,
                            height: rect.height * size.height
                        )
                        SubjectCornerBox(color: activeColor, isOptimal: feedback.isOptimal)
                            .frame(width: max(36, frameRect.width), height: max(36, frameRect.height))
                            .position(x: frameRect.midX, y: frameRect.midY)
                            .animation(.easeOut(duration: 0.14), value: frameRect)
                    }

                    // 目标锚点 + 动态指引箭头
                    if let subjectPt = feedback.subjectAnchor,
                       let targetPt = feedback.targetAnchor {
                        let start = CGPoint(x: subjectPt.x * size.width, y: subjectPt.y * size.height)
                        let end = CGPoint(x: targetPt.x * size.width, y: targetPt.y * size.height)
                        let pixelDistance = hypot(end.x - start.x, end.y - start.y)

                        // 目标构图锚点圆环
                        TargetAnchorRing(color: activeColor, isOptimal: feedback.isOptimal)
                            .position(end)
                            .animation(.easeOut(duration: 0.18), value: end)

                        // 主体中心点
                        Circle()
                            .fill(activeColor)
                            .frame(width: 8, height: 8)
                            .shadow(color: activeColor.opacity(0.6), radius: 4)
                            .position(start)
                            .animation(.easeOut(duration: 0.14), value: start)

                        // 当偏移超出阈值时，绘制主体 -> 目标锚点的动态对齐箭头
                        if !feedback.isOptimal && pixelDistance > 26 {
                            AlignmentArrowShape(start: start, end: end)
                                .stroke(
                                    activeColor,
                                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                                )
                                .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)
                                .animation(.easeOut(duration: 0.14), value: start)
                        }
                    }
                }

                // 3. 点击对焦反馈框
                if let focusPt = focusIndicatorPoint {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(guideAccent, lineWidth: 1.5)
                        .frame(width: 68, height: 68)
                        .position(focusPt)
                        .transition(.scale(scale: 1.25).combined(with: .opacity))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 辅助网格

private struct CompositionGridView: View {
    let rule: CompositionRule

    var body: some View {
        Canvas { context, size in
            let lineColor = Color.white.opacity(0.24)
            let lineWidth: CGFloat = 0.75

            if rule == .center {
                var path = Path()
                path.move(to: CGPoint(x: size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
                path.move(to: CGPoint(x: 0, y: size.height / 2))
                path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                context.stroke(path, with: .color(lineColor), lineWidth: lineWidth)
            } else {
                var path = Path()
                for i in 1...2 {
                    let x = size.width * CGFloat(i) / 3.0
                    let y = size.height * CGFloat(i) / 3.0
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(path, with: .color(lineColor), lineWidth: lineWidth)

                // 四个三分交点微亮提示
                let dotColor = Color.white.opacity(0.42)
                for ix in 1...2 {
                    for iy in 1...2 {
                        let pt = CGPoint(
                            x: size.width * CGFloat(ix) / 3.0,
                            y: size.height * CGFloat(iy) / 3.0
                        )
                        let dotRect = CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)
                        context.fill(Path(ellipseIn: dotRect), with: .color(dotColor))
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
                // 左上
                path.move(to: CGPoint(x: 0, y: len))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: len, y: 0))
                // 右上
                path.move(to: CGPoint(x: w - len, y: 0))
                path.addLine(to: CGPoint(x: w, y: 0))
                path.addLine(to: CGPoint(x: w, y: len))
                // 右下
                path.move(to: CGPoint(x: w, y: h - len))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: w - len, y: h))
                // 左下
                path.move(to: CGPoint(x: len, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.addLine(to: CGPoint(x: 0, y: h - len))
            }
            .stroke(
                color.opacity(isOptimal ? 0.95 : 0.78),
                style: StrokeStyle(lineWidth: isOptimal ? 2.4 : 1.8, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: .black.opacity(0.45), radius: 2)
        }
    }
}

// MARK: - 目标构图锚点圆环

private struct TargetAnchorRing: View {
    let color: Color
    let isOptimal: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(isOptimal ? 0.95 : 0.75), lineWidth: isOptimal ? 2.5 : 1.6)
                .frame(width: isOptimal ? 26 : 30, height: isOptimal ? 26 : 30)

            Circle()
                .fill(color.opacity(isOptimal ? 0.28 : 0.12))
                .frame(width: isOptimal ? 26 : 30, height: isOptimal ? 26 : 30)

            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
        }
        .shadow(color: color.opacity(0.45), radius: isOptimal ? 6 : 2)
    }
}

// MARK: - 动态指引箭头（从主体指向目标锚点）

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

        // 留出起止圆点间距，视觉更干净
        let trimmedStart = CGPoint(x: start.x + ux * 10, y: start.y + uy * 10)
        let trimmedEnd = CGPoint(x: end.x - ux * 18, y: end.y - uy * 18)

        path.move(to: trimmedStart)
        path.addLine(to: trimmedEnd)

        // 箭头双翼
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

// MARK: - 水平仪（常规水平线 + 俯拍双十字）

private struct HorizonIndicatorView: View {
    let horizon: HorizonStatus
    let optimalColor: Color
    let accentColor: Color

    var body: some View {
        let color = horizon.isLevel ? optimalColor : accentColor

        if horizon.isTopDown {
            // 俯拍双十字对齐仪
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
            // 常规手持水平仪（倾斜 > 1.2° 或刚水平时保持清晰反馈）
            ZStack {
                // 固定参考短横线
                HStack(spacing: 74) {
                    Rectangle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 14, height: 1.5)
                    Rectangle()
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 14, height: 1.5)
                }

                // 随手机滚转的动态水平线
                Rectangle()
                    .fill(color)
                    .frame(width: horizon.isLevel ? 86 : 64, height: horizon.isLevel ? 2.0 : 1.6)
                    .rotationEffect(.degrees(-horizon.rollDegrees))
                    .shadow(color: .black.opacity(0.45), radius: 2)
                    .animation(.easeOut(duration: 0.08), value: horizon.rollDegrees)
            }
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
