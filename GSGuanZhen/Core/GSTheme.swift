import SwiftUI
import UIKit

/// GS 观帧 / GS Frame v4.1 全局「清透浅湖蓝 × 通透液态玻璃（Liquid Glass）」设计系统
enum GSTheme {
    // MARK: - 清透浅湖蓝色板（Aqua Lake Mist）

    /// 主强调色：清透浅湖蓝 #4EC5D4
    static let lakePrimary = Color(red: 0.306, green: 0.773, blue: 0.831)
    /// 高光湖色：柔雾浅湖光 #8BE4EE（镜面折射高光 / 构图达标呼吸光）
    static let lakeMist = Color(red: 0.545, green: 0.894, blue: 0.933)
    /// 深湖色：深湖釉蓝 #1E6F7E（渐变过渡与深度衬底）
    static let lakeDeep = Color(red: 0.118, green: 0.435, blue: 0.494)

    /// 烟熏玻璃底色 #0B131A
    static let smokedGlassBase = Color(red: 0.043, green: 0.075, blue: 0.102)
    /// 二级深色页极简画布底色 #060B10
    static let obsidianCanvas = Color(red: 0.024, green: 0.043, blue: 0.063)
    /// 高对比墨青文字（用于湖蓝高亮胶囊与主按钮）
    static let deepInk = Color(red: 0.020, green: 0.075, blue: 0.106)
    /// 克制警示珊瑚红（高光过曝 / 边缘穿帮）
    static let alertCoral = Color(red: 0.965, green: 0.447, blue: 0.478)

    // MARK: - 渐变与镜面光效

    /// 清透浅湖蓝主渐变（用于激活态胶囊与主操作按钮）
    static let lakeGradient = LinearGradient(
        colors: [lakeMist, lakePrimary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// 45° 液态玻璃镜面折射描边（左上湖光高光 → 中段透空 → 右下微反射）
    static func specularRim(highlighted: Bool = false) -> LinearGradient {
        if highlighted {
            return LinearGradient(
                stops: [
                    .init(color: lakeMist.opacity(0.95), location: 0.0),
                    .init(color: lakePrimary.opacity(0.55), location: 0.48),
                    .init(color: Color.white.opacity(0.22), location: 0.75),
                    .init(color: lakeMist.opacity(0.68), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            stops: [
                .init(color: Color.white.opacity(0.36), location: 0.0),
                .init(color: lakeMist.opacity(0.24), location: 0.28),
                .init(color: Color.white.opacity(0.05), location: 0.62),
                .init(color: lakePrimary.opacity(0.26), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// 玻璃顶部漫反射内高光（模拟透明玻璃厚度折射）
    static let topSpecularWash = LinearGradient(
        colors: [
            Color.white.opacity(0.14),
            lakeMist.opacity(0.05),
            Color.clear
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 二级抽屉/Sheet 统一湖光深渊背景（带顶部隐约浅湖雾气光晕）
    static var sheetBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.032, green: 0.062, blue: 0.088),
                    obsidianCanvas,
                    Color(red: 0.020, green: 0.036, blue: 0.054)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    lakePrimary.opacity(0.14),
                    lakeDeep.opacity(0.05),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 340
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - 液态玻璃统一表面修饰器（严格兼容 iOS 16+，零 Material.opacity 错误）

extension View {
    /// 液态玻璃胶囊表面（用于顶栏浮岛、状态胶囊、变焦胶囊）
    func gsLiquidGlassCapsule(
        highlighted: Bool = false,
        tintOpacity: Double = 0.46,
        shadowRadius: CGFloat = 12
    ) -> some View {
        self
            .background {
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(GSTheme.smokedGlassBase.opacity(tintOpacity))
                    Capsule().fill(GSTheme.topSpecularWash)
                }
            }
            .overlay {
                Capsule()
                    .stroke(GSTheme.specularRim(highlighted: highlighted), lineWidth: highlighted ? 1.0 : 0.75)
            }
            .clipShape(Capsule())
            .shadow(
                color: highlighted ? GSTheme.lakePrimary.opacity(0.26) : Color.black.opacity(0.32),
                radius: shadowRadius,
                x: 0,
                y: 5
            )
    }

    /// 液态玻璃圆角卡片表面（用于 PRO 抽屉、变焦大轮盘、二级页面卡片）
    func gsLiquidGlassCard(
        cornerRadius: CGFloat = 20,
        highlighted: Bool = false,
        tintOpacity: Double = 0.54,
        shadowRadius: CGFloat = 16
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(GSTheme.smokedGlassBase.opacity(tintOpacity))
                    shape.fill(GSTheme.topSpecularWash)
                }
            }
            .overlay {
                shape.stroke(GSTheme.specularRim(highlighted: highlighted), lineWidth: highlighted ? 1.05 : 0.75)
            }
            .clipShape(shape)
            .shadow(
                color: highlighted ? GSTheme.lakePrimary.opacity(0.22) : Color.black.opacity(0.34),
                radius: shadowRadius,
                x: 0,
                y: 6
            )
    }

    /// 液态玻璃圆形按键表面（用于快捷图标圆钮）
    func gsLiquidGlassCircle(
        highlighted: Bool = false,
        tintOpacity: Double = 0.46
    ) -> some View {
        self
            .background {
                ZStack {
                    Circle().fill(.ultraThinMaterial)
                    Circle().fill(GSTheme.smokedGlassBase.opacity(tintOpacity))
                    Circle().fill(GSTheme.topSpecularWash)
                }
            }
            .overlay {
                Circle()
                    .stroke(GSTheme.specularRim(highlighted: highlighted), lineWidth: highlighted ? 1.0 : 0.75)
            }
            .clipShape(Circle())
            .shadow(
                color: highlighted ? GSTheme.lakePrimary.opacity(0.24) : Color.black.opacity(0.28),
                radius: 8,
                x: 0,
                y: 3
            )
    }
}

// MARK: - 精密湖蓝光学刻度滑杆（替换系统默认 Slider）

struct GSOpticalSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    var tickCount: Int = 17
    var accent: Color = GSTheme.lakePrimary
    var onEditingChanged: ((Bool) -> Void)? = nil

    @State private var isDragging = false
    @State private var lastHapticStep: Int = -1

    private var normalized: CGFloat {
        let span = max(0.0001, range.upperBound - range.lowerBound)
        let clamped = min(range.upperBound, max(range.lowerBound, value))
        return CGFloat((clamped - range.lowerBound) / span)
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let thumbW: CGFloat = isDragging ? 14 : 11
            let thumbH: CGFloat = isDragging ? 18 : 15
            let usableW = max(1, width - thumbW)
            let thumbCenterX = thumbW * 0.5 + usableW * normalized

            ZStack(alignment: .leading) {
                // 1. 精密背景刻度点阵
                HStack(spacing: 0) {
                    ForEach(0..<tickCount, id: \.self) { idx in
                        let isCenter = idx == tickCount / 2
                        let isMajor = idx % 4 == 0
                        Rectangle()
                            .fill(Color.white.opacity(isCenter ? 0.40 : (isMajor ? 0.22 : 0.11)))
                            .frame(width: 1, height: isCenter ? 8 : (isMajor ? 5.5 : 3.5))
                        if idx < tickCount - 1 {
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.horizontal, thumbW * 0.5)

                // 2. 烟熏玻璃极细底轨
                Capsule()
                    .fill(Color.white.opacity(0.14))
                    .frame(height: 2.5)
                    .padding(.horizontal, thumbW * 0.5)

                // 3. 清透浅湖蓝流光进度条
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.55), GSTheme.lakeMist],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(2, usableW * normalized), height: 2.8)
                    .shadow(color: accent.opacity(0.65), radius: 4)
                    .padding(.leading, thumbW * 0.5)

                // 4. 液态玻璃精密游标胶囊
                RoundedRectangle(cornerRadius: thumbW * 0.45, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white, GSTheme.lakeMist.opacity(0.92)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: thumbW, height: thumbH)
                    .overlay {
                        RoundedRectangle(cornerRadius: thumbW * 0.45, style: .continuous)
                            .stroke(GSTheme.lakePrimary.opacity(0.85), lineWidth: 0.9)
                    }
                    .shadow(color: GSTheme.lakeMist.opacity(isDragging ? 0.75 : 0.35), radius: isDragging ? 7 : 3)
                    .position(x: thumbCenterX, y: geo.size.height * 0.5)
                    .animation(.interactiveSpring(response: 0.18, dampingFraction: 0.85), value: isDragging)
            }
            .frame(height: 26)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged?(true)
                        }
                        let ratio = max(0, min(1, (gesture.location.x - thumbW * 0.5) / usableW))
                        var raw = range.lowerBound + Double(ratio) * (range.upperBound - range.lowerBound)
                        if let step, step > 0 {
                            raw = (raw / step).rounded() * step
                            raw = min(range.upperBound, max(range.lowerBound, raw))
                        }
                        value = raw

                        let hapticBucket = Int((ratio * 24.0).rounded())
                        if hapticBucket != lastHapticStep {
                            lastHapticStep = hapticBucket
                            let gen = UISelectionFeedbackGenerator()
                            gen.selectionChanged()
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        lastHapticStep = -1
                        onEditingChanged?(false)
                    }
            )
        }
        .frame(height: 26)
    }
}

// MARK: - 液态玻璃浅湖蓝精密快门组件

struct GSLiquidShutterButton: View {
    let isOptimal: Bool
    let isCapturing: Bool
    let countdownRemaining: Int
    let autoShutterProgress: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // 1. 最外层液态玻璃底座托环
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 78, height: 78)

                Circle()
                    .fill(GSTheme.smokedGlassBase.opacity(0.42))
                    .frame(width: 78, height: 78)

                // 2. 45° 镜面折射外光圈（构图达标时平滑亮起柔雾浅湖蓝呼吸光晕）
                Circle()
                    .stroke(
                        isOptimal
                            ? GSTheme.specularRim(highlighted: true)
                            : LinearGradient(
                                colors: [Color.white.opacity(0.85), GSTheme.lakeMist.opacity(0.42), Color.white.opacity(0.55)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                        lineWidth: isOptimal ? 2.8 : 2.2
                    )
                    .frame(width: 76, height: 76)
                    .shadow(
                        color: isOptimal ? GSTheme.lakeMist.opacity(0.75) : GSTheme.lakePrimary.opacity(0.18),
                        radius: isOptimal ? 14 : 6
                    )

                // 3. 自动快门 0.6s 充能浅湖蓝光弧
                if autoShutterProgress > 0.02 {
                    Circle()
                        .trim(from: 0, to: CGFloat(min(1.0, autoShutterProgress)))
                        .stroke(
                            GSTheme.lakeGradient,
                            style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 82, height: 82)
                        .shadow(color: GSTheme.lakeMist.opacity(0.85), radius: 6)
                }

                // 4. 内侧极细光学刻度内圈
                Circle()
                    .stroke(
                        isOptimal ? GSTheme.lakeMist.opacity(0.38) : Color.white.opacity(0.16),
                        style: StrokeStyle(lineWidth: 0.75, dash: [2, 3])
                    )
                    .frame(width: 67, height: 67)

                // 5. 珠光液态玻璃快门核心按键
                if countdownRemaining > 0 {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(GSTheme.lakeGradient)
                        .frame(width: 28, height: 28)
                        .overlay {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.white.opacity(0.65), lineWidth: 0.9)
                        }
                        .shadow(color: GSTheme.lakeMist.opacity(0.6), radius: 8)
                } else {
                    let coreSize: CGFloat = isCapturing ? 52 : 59
                    Circle()
                        .fill(
                            isOptimal
                                ? LinearGradient(
                                    colors: [Color.white, GSTheme.lakeMist, GSTheme.lakePrimary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LinearGradient(
                                    colors: [Color.white, Color(red: 0.91, green: 0.97, blue: 0.99)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                        .frame(width: coreSize, height: coreSize)
                        .overlay {
                            Circle()
                                .stroke(Color.white.opacity(0.85), lineWidth: 1.0)
                        }
                        .shadow(color: Color.black.opacity(0.28), radius: 4, y: 2)
                        .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isCapturing)
                }
            }
            .animation(.easeInOut(duration: 0.24), value: isOptimal)
        }
        .disabled(isCapturing)
    }
}
