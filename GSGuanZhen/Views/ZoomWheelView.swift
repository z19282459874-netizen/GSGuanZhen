import SwiftUI
import UIKit

/// GS 观帧 3.2 冰川浅蓝精密光学变焦轮盘
/// 支持：收起态原生焦段快捷胶囊 + 左右滑动/点击展开对数刻度轮盘 + 等效焦距实时显示 + 刻度微震反馈
struct ZoomWheelView: View {
    let currentZoom: CGFloat
    let minZoom: CGFloat
    let maxZoom: CGFloat
    let presets: [CGFloat]
    let onSelectPreset: (CGFloat) -> Void
    let onDragZoom: (CGFloat) -> Void

    @State private var isExpanded: Bool = false
    @State private var dragStartZoom: CGFloat? = nil
    @State private var lastTickIndex: Int = -1
    @State private var collapseWorkItem: DispatchWorkItem?

    private let iceBlue = GSTheme.lakePrimary
    private let optimalIce = GSTheme.lakeMist
    private let deepInk = GSTheme.deepInk

    // 每倍对数（log2）对应的水平滑动像素距离，保证 0.5x→1x→2x→4x→8x→16x 手感完全均匀
    private let pixelsPerDoubling: CGFloat = 115.0

    var body: some View {
        VStack(spacing: 8) {
            if isExpanded {
                expandedDialView
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .bottom)))
            } else {
                collapsedPresetBar
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
            }
        }
        .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.88), value: isExpanded)
        .onDisappear {
            collapseWorkItem?.cancel()
        }
    }

    // MARK: - 收起态：原生焦段快捷胶囊（左右拖动可直接展开轮盘）

    private var collapsedPresetBar: some View {
        HStack(spacing: 6) {
            ForEach(presets, id: \.self) { preset in
                let isActive = isPresetActive(preset)
                Button {
                    if isActive {
                        openDial()
                    } else {
                        triggerLightHaptic()
                        onSelectPreset(preset)
                    }
                } label: {
                        Text(isActive ? formatZoom(currentZoom, includeX: true) : formatZoom(preset, includeX: false))
                            .font(.system(size: isActive ? 11.5 : 10.5, weight: isActive ? .bold : .medium, design: .rounded))
                            .foregroundColor(isActive ? GSTheme.lakeMist : .white.opacity(0.80))
                            .frame(minWidth: isActive ? 40 : 31, minHeight: 30)
                            .padding(.horizontal, isActive ? 4 : 0)
                            .background(isActive ? GSTheme.lakePrimary.opacity(0.22) : Color.white.opacity(0.06))
                            .overlay(
                                Capsule()
                                    .stroke(isActive ? GSTheme.lakeMist.opacity(0.72) : Color.clear, lineWidth: 0.85)
                            )
                            .clipShape(Capsule())
                    }
                }

                // 极简轮盘展开触发点
                Button {
                    openDial()
                } label: {
                    Image(systemName: "dial.medium")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(GSTheme.lakeMist.opacity(0.85))
                        .frame(width: 28, height: 30)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .gsLiquidGlassCapsule(tintOpacity: 0.48, shadowRadius: 12)
        .simultaneousGesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    if !isExpanded {
                        openDial()
                        dragStartZoom = currentZoom
                    }
                    handleDrag(translationX: value.translation.width)
                }
                .onEnded { _ in
                    dragStartZoom = nil
                    scheduleAutoCollapse()
                }
        )
    }

    // MARK: - 展开态：冰川浅蓝精密光学对数刻度轮盘

    private var expandedDialView: some View {
        VStack(spacing: 6) {
            // 顶部倍率 + 等效焦距浮标（点击可立即收起）
            Button {
                closeDial()
            } label: {
                HStack(spacing: 6) {
                    Text(formatZoom(currentZoom, includeX: true))
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundColor(iceBlue)

                    Text("·")
                        .foregroundColor(.white.opacity(0.35))

                    Text("\(equivalentFocalLengthMM(for: currentZoom))mm")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.82))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4.5)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.52, shadowRadius: 10)
            }

            // 精密刻度轮盘主体
            ZStack {
                // 滚动光学刻度尺
                GeometryReader { geo in
                    let centerX = geo.size.width * 0.5
                    let ticks = buildOpticalTicks()

                    Canvas { context, size in
                        let currentLog = log2(max(minZoom, currentZoom))

                        for tick in ticks {
                            let tickLog = log2(tick.value)
                            let dx = (tickLog - currentLog) * pixelsPerDoubling
                            let x = centerX + dx
                            guard x >= -16 && x <= size.width + 16 else { continue }

                            // 距离中心越远，略微弧形下沉与渐淡，呈现高级光学转盘立体感
                            let norm = min(1.0, abs(dx) / (size.width * 0.5))
                            let curveY = norm * norm * 8.0
                            let alpha = max(0.15, 1.0 - norm * 0.82)

                            let lineHeight: CGFloat = tick.isPreset ? 18 : (tick.isMajor ? 13 : 8)
                            let lineWidth: CGFloat = tick.isPreset ? 1.6 : (tick.isMajor ? 1.1 : 0.75)
                            let topY = 14 + curveY

                            var path = Path()
                            path.move(to: CGPoint(x: x, y: topY))
                            path.addLine(to: CGPoint(x: x, y: topY + lineHeight))

                            let color: Color = tick.isPreset
                                ? iceBlue.opacity(alpha)
                                : Color.white.opacity(alpha * (tick.isMajor ? 0.72 : 0.42))
                            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

                            if let label = tick.label {
                                let text = Text(label)
                                    .font(.system(size: tick.isPreset ? 10 : 9, weight: tick.isPreset ? .bold : .medium, design: .rounded))
                                    .foregroundColor(tick.isPreset ? iceBlue.opacity(alpha) : Color.white.opacity(alpha * 0.68))
                                context.draw(text, at: CGPoint(x: x, y: topY + lineHeight + 10))
                            }
                        }
                    }
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .white, location: 0.16),
                            .init(color: .white, location: 0.84),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                // 中心冰川浅蓝固定准星指针
                VStack(spacing: 2) {
                    TrianglePointer()
                        .fill(optimalIce)
                        .frame(width: 7, height: 5)
                    Rectangle()
                        .fill(optimalIce)
                        .frame(width: 1.8, height: 24)
                        .shadow(color: optimalIce.opacity(0.8), radius: 4)
                    Spacer()
                }
                .padding(.top, 5)
                .allowsHitTesting(false)
            }
            .frame(height: 54)
            .gsLiquidGlassCard(cornerRadius: 24, highlighted: true, tintOpacity: 0.52, shadowRadius: 14)
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        collapseWorkItem?.cancel()
                        if dragStartZoom == nil {
                            dragStartZoom = currentZoom
                        }
                        handleDrag(translationX: value.translation.width)
                    }
                    .onEnded { _ in
                        dragStartZoom = nil
                        scheduleAutoCollapse()
                    }
            )

            // 展开态下方的快捷原生档位小点，一键直达 0.5 / 1 / 2 / 3 / 5
            HStack(spacing: 10) {
                ForEach(presets, id: \.self) { preset in
                    let isNear = abs(currentZoom - preset) < 0.08
                    Button {
                        triggerLightHaptic()
                        onSelectPreset(preset)
                        scheduleAutoCollapse()
                    } label: {
                        Text(formatZoom(preset, includeX: true))
                            .font(.system(size: 10.5, weight: isNear ? .bold : .medium, design: .rounded))
                            .foregroundColor(isNear ? deepInk : .white.opacity(0.84))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background {
                                if isNear {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(GSTheme.smokedGlassBase.opacity(0.48))
                                }
                            }
                            .overlay(
                                Capsule().stroke(isNear ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.14), lineWidth: 0.7)
                            )
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    // MARK: - 拖动对数映射与微震反馈

    private func handleDrag(translationX: CGFloat) {
        let startZ = dragStartZoom ?? currentZoom
        // 向左拖放大（刻度左移，右侧更大倍率转入中心指针），与 iPhone 原生相机轮盘方向完全一致
        let deltaLog = -translationX / pixelsPerDoubling
        let rawZoom = startZ * pow(2.0, deltaLog)
        var clamped = max(minZoom, min(maxZoom, rawZoom))

        // 经过本机原生光学档位时施加轻微磁吸，方便精准停在 0.5x / 1x / 2x / 3x / 5x
        for p in presets {
            if abs(clamped - p) < p * 0.025 {
                clamped = p
                break
            }
        }

        // 每跨过约 1/8 倍对数刻度触发一次清脆微震
        let tickIdx = Int((log2(max(minZoom, clamped)) * 10.0).rounded())
        if tickIdx != lastTickIndex {
            lastTickIndex = tickIdx
            let isPresetHit = presets.contains { abs(clamped - $0) < 0.03 }
            if isPresetHit {
                triggerLightHaptic()
            } else {
                let sel = UISelectionFeedbackGenerator()
                sel.selectionChanged()
            }
        }

        onDragZoom(clamped)
    }

    // MARK: - 刻度生成

    private struct OpticalTick {
        let value: CGFloat
        let isPreset: Bool
        let isMajor: Bool
        let label: String?
    }

    private func buildOpticalTicks() -> [OpticalTick] {
        var result: [OpticalTick] = []
        let minLog = log2(max(0.5, minZoom))
        let maxLog = log2(max(minZoom + 0.1, maxZoom))
        let stepsPerDoubling = 10
        let totalSteps = Int(ceil((maxLog - minLog) * CGFloat(stepsPerDoubling)))

        for i in 0...totalSteps {
            let logVal = minLog + CGFloat(i) / CGFloat(stepsPerDoubling)
            let val = pow(2.0, logVal)
            if val > maxZoom + 0.05 { break }
            let isMajor = (i % 5 == 0)
            result.append(OpticalTick(value: val, isPreset: false, isMajor: isMajor, label: nil))
        }

        // 注入所有本机原生光学档位与整倍数主刻度标签
        var labeledValues: [CGFloat] = presets
        let standardLabels: [CGFloat] = [1, 2, 3, 5, 10, 15, 20, 25]
        for s in standardLabels where s >= minZoom && s <= maxZoom {
            if !labeledValues.contains(where: { abs($0 - s) < 0.15 }) {
                labeledValues.append(s)
            }
        }

        for v in labeledValues {
            let isPreset = presets.contains { abs($0 - v) < 0.08 }
            result.append(
                OpticalTick(
                    value: v,
                    isPreset: isPreset,
                    isMajor: true,
                    label: formatZoom(v, includeX: false)
                )
            )
        }
        return result
    }

    // MARK: - 交互辅助

    private func openDial() {
        isExpanded = true
        triggerLightHaptic()
        scheduleAutoCollapse()
    }

    private func closeDial() {
        collapseWorkItem?.cancel()
        isExpanded = false
    }

    private func scheduleAutoCollapse() {
        collapseWorkItem?.cancel()
        let item = DispatchWorkItem {
            isExpanded = false
        }
        collapseWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: item)
    }

    private func triggerLightHaptic() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }

    private func isPresetActive(_ preset: CGFloat) -> Bool {
        // 找出距离 currentZoom 最近的那个预设档位并高亮它
        guard let nearest = presets.min(by: { abs($0 - currentZoom) < abs($1 - currentZoom) }) else {
            return false
        }
        return abs(nearest - preset) < 0.01
    }

    private func equivalentFocalLengthMM(for zoom: CGFloat) -> Int {
        // iPhone 主摄 1x 等效焦距为 24mm（0.5x ≈ 13mm，2x ≈ 48mm，3x ≈ 72mm，5x ≈ 120mm）
        if zoom <= 0.52 { return 13 }
        return max(13, Int((zoom * 24.0).rounded()))
    }

    private func formatZoom(_ factor: CGFloat, includeX: Bool) -> String {
        let roundedTenth = (factor * 10.0).rounded() / 10.0
        let suffix = includeX ? "x" : ""
        if roundedTenth < 1.0 {
            return String(format: "%.1f%@", roundedTenth, suffix)
        }
        if abs(roundedTenth - roundedTenth.rounded()) < 0.05 || roundedTenth >= 10.0 {
            return "\(Int(roundedTenth.rounded()))\(suffix)"
        }
        return String(format: "%.1f%@", roundedTenth, suffix)
    }
}

private struct TrianglePointer: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}
