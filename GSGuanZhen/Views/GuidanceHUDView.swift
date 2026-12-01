import AVFoundation
import SwiftUI

/// GS 观帧 / GS Frame v4.0 冰川浅蓝极简顶栏 + 双层 PRO 切换 + 通透大师导演胶囊 + 解锁目标快捷标
struct GuidanceHUDView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var loc = LocalizationManager.shared
    var onOpenMasterLibrary: () -> Void
    var onOpenRecipes: () -> Void

    private let iceBlue = Color(red: 0.58, green: 0.84, blue: 1.00)
    private let optimalIce = Color(red: 0.44, green: 0.93, blue: 0.98)
    private let deepInk = Color(red: 0.04, green: 0.12, blue: 0.22)
    private let alertColor = Color(red: 0.98, green: 0.48, blue: 0.48)

    var body: some View {
        VStack(spacing: 10) {
            // 1. 纯净极简顶栏
            HStack(spacing: 6) {
                // 闪光灯
                Button(action: { camera.cycleFlashMode() }) {
                    Image(systemName: flashSymbolName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(camera.flashMode == .on ? iceBlue : .white.opacity(0.85))
                        .frame(width: 32, height: 32)
                        .background(.ultraThinMaterial)
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.6))
                        .clipShape(Circle())
                }

                // 6 大经典画幅切换（4:3 / 3:2 / 16:9 / 1:1 / 65:24 XPan / 2.39:1）
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        camera.aspectRatioMode = camera.aspectRatioMode.next
                    }
                    AcousticHapticEngine.shared.playDialTick()
                }) {
                    Text(camera.aspectRatioMode.rawValue)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(camera.aspectRatioMode == .full ? .white.opacity(0.88) : iceBlue)
                        .padding(.horizontal, 8)
                        .frame(height: 32)
                        .background(.ultraThinMaterial)
                        .overlay(
                            Capsule()
                                .stroke(
                                    camera.aspectRatioMode == .full ? Color.white.opacity(0.12) : iceBlue.opacity(0.60),
                                    lineWidth: 0.8
                                )
                        )
                        .clipShape(Capsule())
                }

                Spacer()

                // 极简品牌标识 & 大师库入口
                Button(action: onOpenMasterLibrary) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(iceBlue)
                            .frame(width: 5, height: 5)
                            .shadow(color: iceBlue.opacity(0.8), radius: 3)
                        Text(loc.brandName)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .tracking(0.6)
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(iceBlue.opacity(0.9))
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 32)
                    .background(.ultraThinMaterial)
                    .overlay(Capsule().stroke(iceBlue.opacity(0.32), lineWidth: 0.75))
                    .clipShape(Capsule())
                }

                Spacer()

                // 摄影配方 Recipe 入口
                Button(action: onOpenRecipes) {
                    Image(systemName: "camera.filters")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(camera.isMasterToneEnabled ? iceBlue : .white.opacity(0.5))
                        .frame(width: 32, height: 32)
                        .background(.ultraThinMaterial)
                        .overlay(Circle().stroke(iceBlue.opacity(0.38), lineWidth: 0.7))
                        .clipShape(Circle())
                }

                // 双层核心切换键：PRO 专业手动抽屉开关
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                        camera.isProDrawerOpen.toggle()
                    }
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Text("PRO")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(camera.isProDrawerOpen ? deepInk : iceBlue)
                        .padding(.horizontal, 9)
                        .frame(height: 32)
                        .background(camera.isProDrawerOpen ? iceBlue : Color.black.opacity(0.42))
                        .overlay(Capsule().stroke(iceBlue.opacity(0.55), lineWidth: 0.8))
                        .clipShape(Capsule())
                }

                // AI 导演总开关
                Button(action: { camera.isAIEnabled.toggle() }) {
                    Text("AI")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(camera.isAIEnabled ? deepInk : .white.opacity(0.55))
                        .frame(width: 32, height: 32)
                        .background(camera.isAIEnabled ? iceBlue : Color.black.opacity(0.35))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)

            // 2. 极简两层悬浮大师导演状态（把画面空间留给摄影本身）
            if camera.isAIEnabled {
                let fb = camera.feedback
                let master = fb.activeMaster
                let accent = fb.isOptimal ? optimalIce : iceBlue

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Button(action: onOpenMasterLibrary) {
                            HStack(spacing: 4) {
                                Image(systemName: fb.isMasterAutoMatched ? "sparkles" : master.domain.symbolName)
                                    .font(.system(size: 10, weight: .semibold))
                                Text(master.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(accent.opacity(0.14))
                            .clipShape(Capsule())
                        }

                        Text(fb.primaryHint)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        ScoreBadgeView(score: fb.score, color: accent)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial)
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(fb.isOptimal ? 0.72 : 0.24), lineWidth: 0.85)
                    )
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 4)

                    // 副信息行：轻点解锁按钮 / 人像导演 / 穿帮警告 / 识别元素
                    HStack(spacing: 6) {
                        if fb.isTargetLocked, let lockedName = fb.lockedTargetLabel {
                            Button {
                                camera.unlockTrackedTarget()
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 9))
                                    Text(loc.t("已锁 \(lockedName) · 点此解锁", en: "Locked: \(lockedName) ×", ja: "ロック: \(lockedName) ×"))
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundColor(deepInk)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(iceBlue)
                                .clipShape(Capsule())
                            }
                        } else if !fb.lighting.clutterEdges.isEmpty {
                            Label(loc.t("边缘穿帮", en: "Edge Clutter", ja: "端の映り込み"), systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(alertColor)
                        } else if fb.lighting.overexposedRatio > 0.14 {
                            Label(loc.t("高光偏亮", en: "Highlight Clip", ja: "白飛び注意"), systemImage: "sun.max.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(alertColor)
                        } else if fb.portraitPose.isActive {
                            Label(loc.t("人像导演", en: "Pose Director", ja: "人物ガイド"), systemImage: "figure.stand")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(optimalIce)
                        } else if !fb.detectedElements.isEmpty {
                            Text(fb.detectedElements.prefix(3).map(\.title).joined(separator: " · "))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(iceBlue.opacity(0.95))
                        }

                        if let secondary = fb.secondaryHint {
                            Text("|")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.25))
                            Text(secondary)
                                .font(.system(size: 10.5, weight: .regular))
                                .foregroundColor(.white.opacity(0.84))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.40))
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 14)
                .animation(.easeOut(duration: 0.2), value: fb.primaryHint)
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
}

private struct ScoreBadgeView: View {
    let score: Int
    let color: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 1.8)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, score))) / 100.0)
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)")
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.95))
        }
        .frame(width: 26, height: 26)
    }
}
