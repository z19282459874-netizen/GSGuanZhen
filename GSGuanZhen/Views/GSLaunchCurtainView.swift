import SwiftUI

/// GS 观帧 / GS Frame 极简瑞士光学光圈启幕动画（约 0.5s 品牌仪式感 + 零黑屏衔接）：
/// 与 LaunchBackground (#071018) 无缝同色，启动瞬间并行预热相机硬件，
/// 动画完成且首帧就绪后如光学光圈般丝滑揭幕，彻底告别启动卡顿与黑屏闪烁。
struct GSLaunchCurtainView: View {
    let isFirstFrameReady: Bool
    let onFinished: () -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @State private var ringScale: CGFloat = 0.84
    @State private var ringOpacity: Double = 0.0
    @State private var irisOpening: Bool = false
    @State private var minimumTimeElapsed: Bool = false
    @State private var didDismiss: Bool = false

    var body: some View {
        ZStack {
            // 与 Info.plist LaunchBackground (#070A0F) 严格同色，杜绝冷启动闪黑
            Color(red: 0.027, green: 0.039, blue: 0.059)
                .ignoresSafeArea()

            // 克制冰川浅蓝光学折射微光（严格控制在 10% 以内焦点面积）
            RadialGradient(
                colors: [
                    GSTheme.lakePrimary.opacity(0.13),
                    Color.clear
                ],
                center: .center,
                startRadius: 10,
                endRadius: 190
            )
            .ignoresSafeArea()
            .opacity(irisOpening ? 0 : 1)

            VStack(spacing: 18) {
                // 瑞士极简黑白蓝光学取景光圈徽标
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.16), lineWidth: 1.0)
                        .frame(width: 74, height: 74)

                    Circle()
                        .trim(from: 0.08, to: 0.92)
                        .stroke(
                            GSTheme.lakeGradient,
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                        )
                        .frame(width: 58, height: 58)
                        .rotationEffect(.degrees(irisOpening ? 55 : -35))
                        .shadow(color: GSTheme.lakeMist.opacity(0.55), radius: 8)

                    // 四角极细瑞士取景框角标
                    SwissFrameCorners()
                        .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .frame(width: 28, height: 28)

                    Circle()
                        .fill(GSTheme.lakeMist)
                        .frame(width: 5.5, height: 5.5)
                        .shadow(color: GSTheme.lakeMist.opacity(0.85), radius: 5)
                }
                .scaleEffect(irisOpening ? 1.24 : ringScale)

                VStack(spacing: 5) {
                    Text(loc.brandName)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .tracking(3.2)
                        .foregroundColor(.white.opacity(0.95))

                    Text("OPTICAL AI · v9.0")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .tracking(2.2)
                        .foregroundColor(GSTheme.lakeMist.opacity(0.82))
                }
                .opacity(irisOpening ? 0 : 1)
            }
            .opacity(ringOpacity)
        }
        .opacity(irisOpening ? 0 : 1)
        .allowsHitTesting(!irisOpening)
        .onAppear {
            withAnimation(.easeOut(duration: 0.28)) {
                ringScale = 1.0
                ringOpacity = 1.0
            }

            // 至少保留 ~0.48s 瑞士极简品牌仪式感
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
                minimumTimeElapsed = true
                attemptReveal()
            }

            // 安全兜底（如权限弹窗或模拟器无相机流），1.35s 后强制揭幕绝不卡死
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
                triggerReveal()
            }
        }
        .onChange(of: isFirstFrameReady) { ready in
            if ready {
                attemptReveal()
            }
        }
    }

    private func attemptReveal() {
        if minimumTimeElapsed && isFirstFrameReady {
            triggerReveal()
        }
    }

    private func triggerReveal() {
        guard !didDismiss else { return }
        didDismiss = true
        withAnimation(.easeInOut(duration: 0.28)) {
            irisOpening = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            onFinished()
        }
    }
}

/// 后台切回前台时的柔光液态玻璃遮罩（相机重连首帧就绪即刻淡出，永不闪黑）
struct ResumeGlassCurtainView: View {
    var body: some View {
        ZStack {
            Color(red: 0.027, green: 0.063, blue: 0.094)
                .opacity(0.72)
                .ignoresSafeArea()
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
            Circle()
                .stroke(GSTheme.lakeMist.opacity(0.45), lineWidth: 1.4)
                .frame(width: 36, height: 36)
        }
        .allowsHitTesting(false)
    }
}

private struct SwissFrameCorners: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let len: CGFloat = 7
        // TL
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))
        // TR
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))
        // BR
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        // BL
        p.move(to: CGPoint(x: rect.minX + len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        return p
    }
}
