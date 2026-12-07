import SwiftUI

/// GS Frame v9.0 专业电影监视器精密触觉滚轮（支持 EV 曝光 / 光学变焦 / 胶片滤镜强度三模极速微调）
/// 采用金属蚀刻毫米刻度线 + 冰川浅蓝中心准星 + 步进 CoreHaptics 机械表冠阻尼反馈
struct PrecisionDialWheel: View {
    enum DialParameter: String, CaseIterable, Identifiable {
        case ev = "EV"
        case zoom = "ZOOM"
        case lut = "LUT"

        var id: String { rawValue }
    }

    @ObservedObject var camera: CameraManager
    @Binding var activeParam: DialParameter
    var compact: Bool = false

    @State private var dragStartValue: Double = 0
    @State private var isDragging: Bool = false
    @State private var lastTickIndex: Int = 0

    private var currentValue: Double {
        switch activeParam {
        case .ev: return Double(camera.exposureBias)
        case .zoom: return Double(camera.displayZoomFactor)
        case .lut: return camera.filmOptics.lutIntensity
        }
    }

    private var valueRange: ClosedRange<Double> {
        switch activeParam {
        case .ev: return -2.0...2.0
        case .zoom: return Double(camera.minDisplayZoomFactor)...Double(min(10.0, max(camera.maxDisplayZoomFactor, 2.0)))
        case .lut: return 0.0...1.0
        }
    }

    private var formattedValue: String {
        switch activeParam {
        case .ev:
            return String(format: "%+.1f EV", camera.exposureBias)
        case .zoom:
            return String(format: "%.1fx", camera.displayZoomFactor)
        case .lut:
            return "\(Int((camera.filmOptics.lutIntensity * 100).rounded()))%"
        }
    }

    private func applyValue(_ raw: Double) {
        let clamped = max(valueRange.lowerBound, min(valueRange.upperBound, raw))
        switch activeParam {
        case .ev:
            let q = (clamped * 10.0).rounded() / 10.0
            camera.setExposureBias(Float(q))
        case .zoom:
            let q = (clamped * 10.0).rounded() / 10.0
            camera.setZoom(displayFactor: CGFloat(q), ramp: false)
        case .lut:
            var opt = camera.filmOptics
            opt.lutIntensity = (clamped * 20.0).rounded() / 20.0
            camera.filmOptics = opt
        }
    }

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            // 三模参数切换胶囊
            HStack(spacing: 3) {
                ForEach(DialParameter.allCases) { param in
                    let isSel = activeParam == param
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            activeParam = param
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(param.rawValue)
                            .font(.system(size: compact ? 9 : 9.5, weight: isSel ? .bold : .semibold, design: .monospaced))
                            .foregroundColor(isSel ? GSTheme.deepInk : .white.opacity(0.68))
                            .padding(.horizontal, compact ? 6 : 7)
                            .frame(height: compact ? 20 : 22)
                            .background(
                                isSel ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.06)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // 机械表冠刻度滑轨
            GeometryReader { geo in
                let w = geo.size.width
                let norm = (currentValue - valueRange.lowerBound) / max(0.001, valueRange.upperBound - valueRange.lowerBound)
                let tickCount = compact ? 25 : 31

                ZStack {
                    Canvas { ctx, size in
                        let cy = size.height * 0.5
                        let centerX = size.width * 0.5
                        let offsetPx = CGFloat(0.5 - norm) * (size.width * 0.85)

                        for i in 0..<tickCount {
                            let frac = CGFloat(i) / CGFloat(max(1, tickCount - 1))
                            let x = frac * size.width * 0.85 + size.width * 0.075 + offsetPx * 0.55
                            guard x >= 4 && x <= size.width - 4 else { continue }

                            let distFromCenter = abs(x - centerX) / (size.width * 0.5)
                            let fade = max(0.12, 1.0 - distFromCenter * 0.92)
                            let isMajor = (i % 5 == 0)
                            let tickH: CGFloat = isMajor ? (compact ? 11 : 13) : (compact ? 6 : 7.5)
                            var p = Path()
                            p.move(to: CGPoint(x: x, y: cy - tickH * 0.5))
                            p.addLine(to: CGPoint(x: x, y: cy + tickH * 0.5))
                            ctx.stroke(
                                p,
                                with: .color(Color.white.opacity((isMajor ? 0.86 : 0.42) * fade)),
                                style: StrokeStyle(lineWidth: isMajor ? 1.3 : 0.9, lineCap: .round)
                            )
                        }

                        // 中央冰川浅蓝基准指针
                        var needle = Path()
                        needle.move(to: CGPoint(x: centerX, y: 3))
                        needle.addLine(to: CGPoint(x: centerX, y: size.height - 3))
                        ctx.stroke(
                            needle,
                            with: .color(GSTheme.lakeMist),
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { gesture in
                            if !isDragging {
                                isDragging = true
                                dragStartValue = currentValue
                                lastTickIndex = Int((norm * 40.0).rounded())
                            }
                            let span = valueRange.upperBound - valueRange.lowerBound
                            let deltaRatio = Double(gesture.translation.width / max(80, w * 0.85))
                            let nextVal = max(valueRange.lowerBound, min(valueRange.upperBound, dragStartValue + deltaRatio * span))
                            let nextNorm = (nextVal - valueRange.lowerBound) / max(0.001, span)
                            let nextTick = Int((nextNorm * 40.0).rounded())
                            if nextTick != lastTickIndex {
                                lastTickIndex = nextTick
                                AcousticHapticEngine.shared.playDialTick()
                            }
                            applyValue(nextVal)
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
            }
            .frame(height: compact ? 24 : 28)

            // 实时等宽光学数值读数（双击复位默认）
            Text(formattedValue)
                .font(.system(size: compact ? 10 : 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(GSTheme.lakeMist)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: compact ? 44 : 52, alignment: .trailing)
                .onTapGesture(count: 2) {
                    switch activeParam {
                    case .ev: camera.setExposureBias(0)
                    case .zoom: camera.setZoom(displayFactor: 1.0, ramp: true)
                    case .lut:
                        var opt = camera.filmOptics
                        opt.lutIntensity = 0.88
                        camera.filmOptics = opt
                    }
                    AcousticHapticEngine.shared.playFocusLock()
                }
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 5 : 6)
        .gsLiquidGlassCapsule(highlighted: isDragging, tintOpacity: 0.48, shadowRadius: 8)
    }
}
