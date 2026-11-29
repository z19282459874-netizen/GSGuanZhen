import AVFoundation
import SwiftUI

/// 顶部功能栏 + 悬浮 AI 实时构图提示胶囊
struct GuidanceHUDView: View {
    @ObservedObject var camera: CameraManager

    private let optimalColor = Color(red: 0.22, green: 0.88, blue: 0.56)
    private let guideAccent = Color(red: 0.98, green: 0.84, blue: 0.35)

    var body: some View {
        VStack(spacing: 12) {
            // 顶部极简操作栏
            HStack {
                // 闪光灯切换
                Button(action: { camera.cycleFlashMode() }) {
                    Image(systemName: flashSymbolName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(camera.flashMode == .on ? guideAccent : .white)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }

                Spacer()

                // 品牌标识
                Text("GS 观帧")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Capsule())

                Spacer()

                HStack(spacing: 8) {
                    // 网格开关
                    Button(action: { camera.isGridVisible.toggle() }) {
                        Image(systemName: "grid")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(camera.isGridVisible ? guideAccent : .white.opacity(0.65))
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }

                    // AI 构图开关
                    Button(action: { camera.isAIEnabled.toggle() }) {
                        Text("AI")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(camera.isAIEnabled ? .black : .white.opacity(0.7))
                            .frame(width: 38, height: 38)
                            .background(camera.isAIEnabled ? guideAccent : Color.black.opacity(0.45))
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 18)

            // 实时 AI 构图状态与方向提示胶囊
            if camera.isAIEnabled {
                let fb = camera.feedback
                let badgeColor = fb.isOptimal ? optimalColor : guideAccent

                VStack(spacing: 4) {
                    HStack(spacing: 10) {
                        // 场景标签
                        HStack(spacing: 4) {
                            Image(systemName: fb.scene.symbolName)
                                .font(.system(size: 12, weight: .semibold))
                            Text(fb.scene.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(badgeColor.opacity(0.16))
                        .clipShape(Capsule())

                        // 主提示语
                        Text(fb.primaryHint)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        // 实时构图分环
                        ScoreBadgeView(score: fb.score, color: badgeColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .overlay(
                        Capsule()
                            .stroke(badgeColor.opacity(fb.isOptimal ? 0.85 : 0.25), lineWidth: 1)
                    )
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)

                    // 实时识别出的画面元素胶囊（山、水、天、地、云、雾、花、城、宠、食等）
                    if !fb.detectedElements.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(fb.detectedElements) { tag in
                                HStack(spacing: 4) {
                                    Image(systemName: tag.symbolName)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(tagTintColor(for: tag.group))
                                    Text(tag.title)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.46))
                                .overlay(
                                    Capsule()
                                        .stroke(tagTintColor(for: tag.group).opacity(0.45), lineWidth: 0.8)
                                )
                                .clipShape(Capsule())
                            }
                        }
                        .transition(.opacity)
                        .animation(.easeOut(duration: 0.2), value: fb.detectedElements.map(\.id))
                    }

                    // 次级提示（例如留白/微调角度/元素专属构图贴士）
                    if let secondary = fb.secondaryHint {
                        Text(secondary)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.48))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 16)
                .animation(.easeOut(duration: 0.16), value: fb.primaryHint)
            }
        }
    }

    private var flashSymbolName: String {
        switch camera.flashMode {
        case .auto: return "bolt.badge.a"
        case .on: return "bolt.fill"
        case .off: return "bolt.slash"
        @unknown default: return "bolt.badge.a"
        }
    }

    private func tagTintColor(for group: SemanticGroup) -> Color {
        switch group {
        case .mountain: return Color(red: 0.38, green: 0.86, blue: 0.68)
        case .water: return Color(red: 0.36, green: 0.78, blue: 0.98)
        case .sky: return Color(red: 0.55, green: 0.82, blue: 1.00)
        case .cloudFog: return Color(red: 0.84, green: 0.90, blue: 0.96)
        case .earth: return Color(red: 0.62, green: 0.88, blue: 0.45)
        case .urban: return Color(red: 0.98, green: 0.78, blue: 0.42)
        case .food: return Color(red: 1.00, green: 0.64, blue: 0.36)
        case .animal: return Color(red: 1.00, green: 0.74, blue: 0.52)
        case .portrait: return Color(red: 0.98, green: 0.62, blue: 0.76)
        case .object: return Color(red: 0.78, green: 0.76, blue: 0.96)
        }
    }
}

private struct ScoreBadgeView: View {
    let score: Int
    let color: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, score))) / 100.0)
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(width: 28, height: 28)
    }
}
