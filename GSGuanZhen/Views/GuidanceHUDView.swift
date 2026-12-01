import AVFoundation
import SwiftUI

/// GS 观帧 3.0 顶部功能栏 + 世界大师导演构图胶囊 + 万物语义/光影/穿帮徽章
struct GuidanceHUDView: View {
    @ObservedObject var camera: CameraManager
    var onOpenMasterLibrary: () -> Void

    private let optimalColor = Color(red: 0.22, green: 0.88, blue: 0.56)
    private let guideAccent = Color(red: 0.98, green: 0.84, blue: 0.35)
    private let alertColor = Color(red: 0.98, green: 0.42, blue: 0.36)

    var body: some View {
        VStack(spacing: 10) {
            // 顶部极简操作栏
            HStack(spacing: 8) {
                // 闪光灯
                Button(action: { camera.cycleFlashMode() }) {
                    Image(systemName: flashSymbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(camera.flashMode == .on ? guideAccent : .white)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }

                // 电影画幅一键切换（4:3 / 16:9 / 2.35:1）
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        camera.aspectRatioMode = camera.aspectRatioMode.next
                    }
                }) {
                    Text(camera.aspectRatioMode.rawValue)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(camera.aspectRatioMode == .full ? .white.opacity(0.9) : guideAccent)
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                        .background(.ultraThinMaterial)
                        .overlay(
                            Capsule()
                                .stroke(camera.aspectRatioMode == .full ? Color.clear : guideAccent.opacity(0.75), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }

                Spacer()

                // 大师灵感库快速入口（点击打开 24 位世界大师库）
                Button(action: onOpenMasterLibrary) {
                    HStack(spacing: 5) {
                        Image(systemName: "globe.asia.australia.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(guideAccent)
                        Text("GS 观帧 · 大师库")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.95))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Color.black.opacity(0.42))
                    .overlay(Capsule().stroke(guideAccent.opacity(0.45), lineWidth: 0.8))
                    .clipShape(Capsule())
                }

                Spacer()

                // 大师影调一键开关（实时预览 + 成片调色）
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        camera.isMasterToneEnabled.toggle()
                    }
                }) {
                    Image(systemName: "camera.filters")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(camera.isMasterToneEnabled ? guideAccent : .white.opacity(0.55))
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial)
                        .overlay(
                            Circle()
                                .stroke(camera.isMasterToneEnabled ? guideAccent.opacity(0.65) : Color.clear, lineWidth: 1)
                        )
                        .clipShape(Circle())
                }

                // 辅助线开关
                Button(action: { camera.isGridVisible.toggle() }) {
                    Image(systemName: "grid")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(camera.isGridVisible ? guideAccent : .white.opacity(0.65))
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }

                // AI 导演开关
                Button(action: { camera.isAIEnabled.toggle() }) {
                    Text("AI")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(camera.isAIEnabled ? .black : .white.opacity(0.7))
                        .frame(width: 36, height: 36)
                        .background(camera.isAIEnabled ? guideAccent : Color.black.opacity(0.45))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)

            // 实时世界大师导演构图状态胶囊
            if camera.isAIEnabled {
                let fb = camera.feedback
                let master = fb.activeMaster
                let badgeColor = fb.isOptimal ? optimalColor : guideAccent

                VStack(spacing: 5) {
                    HStack(spacing: 8) {
                        // 当前激活的世界摄影大师徽章（点击可切换大师）
                        Button(action: onOpenMasterLibrary) {
                            HStack(spacing: 4) {
                                Image(systemName: fb.isMasterAutoMatched ? "sparkles" : master.domain.symbolName)
                                    .font(.system(size: 10.5, weight: .bold))
                                Text(master.name)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(badgeColor)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(badgeColor.opacity(0.18))
                            .clipShape(Capsule())
                        }

                        // 动态机位提示
                        Text(fb.primaryHint)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.80)

                        // 实时评分环
                        ScoreBadgeView(score: fb.score, color: badgeColor)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial)
                    .overlay(
                        Capsule()
                            .stroke(badgeColor.opacity(fb.isOptimal ? 0.85 : 0.28), lineWidth: 1)
                    )
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)

                    // 大师国籍/流派/影调状态条 + 实时识别元素徽章
                    HStack(spacing: 6) {
                        HStack(spacing: 4) {
                            Text(master.origin)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(guideAccent)
                            Text("·")
                                .foregroundColor(.white.opacity(0.4))
                            Text(master.schoolTitle)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(.white.opacity(0.92))
                            if camera.isMasterToneEnabled && master.tonePreset != .natural {
                                Text("· \(master.tonePreset.rawValue)")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.white.opacity(0.72))
                            }
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Color.black.opacity(0.50))
                        .clipShape(Capsule())
                    }

                    // 实时画面元素胶囊 + 光影/穿帮警示徽章
                    if !fb.detectedElements.isEmpty || fb.lighting.lightingAlert != nil || !fb.lighting.clutterEdges.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(fb.detectedElements) { tag in
                                HStack(spacing: 3) {
                                    Image(systemName: tag.symbolName)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(tagTintColor(for: tag.group))
                                    Text(tag.title)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Color.black.opacity(0.48))
                                .overlay(
                                    Capsule()
                                        .stroke(tagTintColor(for: tag.group).opacity(0.45), lineWidth: 0.8)
                                )
                                .clipShape(Capsule())
                            }

                            if !fb.lighting.clutterEdges.isEmpty {
                                HStack(spacing: 3) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 9))
                                    Text("边缘穿帮")
                                        .font(.system(size: 10.5, weight: .bold))
                                }
                                .foregroundColor(alertColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(alertColor.opacity(0.18))
                                .overlay(Capsule().stroke(alertColor.opacity(0.55), lineWidth: 0.8))
                                .clipShape(Capsule())
                            } else if fb.lighting.overexposedRatio > 0.14 {
                                HStack(spacing: 3) {
                                    Image(systemName: "sun.max.trianglebadge.exclamationmark")
                                        .font(.system(size: 9))
                                    Text("高光过曝")
                                        .font(.system(size: 10.5, weight: .bold))
                                }
                                .foregroundColor(alertColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(alertColor.opacity(0.18))
                                .clipShape(Capsule())
                            }
                        }
                        .transition(.opacity)
                        .animation(.easeOut(duration: 0.2), value: fb.detectedElements.map(\.id))
                    }

                    // 摄影师专属构图/光影贴士
                    if let secondary = fb.secondaryHint {
                        Text(secondary)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.88))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.52))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 14)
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
        case .light: return Color(red: 1.00, green: 0.84, blue: 0.38)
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
