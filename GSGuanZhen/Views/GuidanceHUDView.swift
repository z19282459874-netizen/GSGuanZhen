import AVFoundation
import SwiftUI

/// GS 观帧 / GS Frame v8.1 冰川浅蓝液态玻璃顶栏与模板实时指引 HUD
/// 极简去重架构：左浮岛（设置｜闪光灯｜画幅｜纯净）· 中央拍摄风格模板入口 · 右浮岛（PRO｜AI）· AI 导演胶囊与模板三步指引卡
struct GuidanceHUDView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var governor = ThermalPerformanceGovernor.shared
    @ObservedObject private var settings = AppSettingsStore.shared
    @ObservedObject private var orientationController = OrientationController.shared
    var onOpenMasterLibrary: () -> Void
    var onOpenRecipes: () -> Void
    var onOpenSettings: () -> Void

    @State private var isTemplateChecklistExpanded: Bool = false

    private var activeManualTemplate: MasterStyle? {
        camera.masterSelection.manualMaster
    }

    var body: some View {
        VStack(spacing: 10) {
            // 1. 分组液态玻璃极简顶栏（高留白、零截断）
            HStack(spacing: 6) {
                // 左液态玻璃浮岛：设置 | 闪光灯 | 画幅比例 | 纯净
                HStack(spacing: 0) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.86))
                            .frame(width: 29, height: 32)
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 0.7, height: 14)

                    Button {
                        camera.cycleFlashMode()
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: flashSymbolName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(camera.flashMode == .on ? GSTheme.lakeMist : .white.opacity(0.86))
                            .frame(width: 29, height: 32)
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 0.7, height: 14)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            camera.aspectRatioMode = camera.aspectRatioMode.next
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(camera.aspectRatioMode.rawValue)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(camera.aspectRatioMode == .full ? .white.opacity(0.88) : GSTheme.lakeMist)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 7)
                            .frame(height: 32)
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 0.7, height: 14)

                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            settings.isZenViewfinderMode.toggle()
                            if settings.isZenViewfinderMode {
                                camera.isProDrawerOpen = false
                            }
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: settings.isZenViewfinderMode ? "eye.slash.fill" : "viewfinder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(settings.isZenViewfinderMode ? GSTheme.lakeMist : .white.opacity(0.84))
                            .frame(width: 28, height: 32)
                    }
                }
                .gsLiquidGlassCapsule(highlighted: camera.aspectRatioMode != .full || camera.flashMode == .on || settings.isZenViewfinderMode)

                Spacer(minLength: 2)

                // 中央拍摄风格分块与模板快捷浮岛（移除冗余横屏角标，彻底零截断）
                Button(action: onOpenMasterLibrary) {
                    HStack(spacing: 5) {
                        if let manual = activeManualTemplate {
                            Image(systemName: manual.domain.symbolName)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(GSTheme.lakeMist)
                        } else {
                            Circle()
                                .fill(GSTheme.lakeGradient)
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: GSTheme.lakeMist.opacity(0.9), radius: 4)
                        }

                        Text(activeManualTemplate?.localizedName ?? loc.t("风格模板", en: "Styles", ja: "スタイル"))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .tracking(0.3)
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(GSTheme.lakeMist.opacity(0.85))
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                }
                .gsLiquidGlassCapsule(highlighted: activeManualTemplate != nil || camera.isAutoFilmLookEnabled)

                Spacer(minLength: 2)

                // 右液态玻璃浮岛：PRO 专业抽屉 | AI 构图总开关
                HStack(spacing: 2) {
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            camera.isProDrawerOpen.toggle()
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text("PRO")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(camera.isProDrawerOpen ? GSTheme.deepInk : GSTheme.lakeMist)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 7.5)
                            .frame(height: 26)
                            .background {
                                if camera.isProDrawerOpen {
                                    Capsule().fill(GSTheme.lakeGradient)
                                }
                            }
                            .clipShape(Capsule())
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 0.7, height: 13)

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            camera.isAIEnabled.toggle()
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text("AI")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(camera.isAIEnabled ? GSTheme.deepInk : .white.opacity(0.58))
                            .frame(width: 26, height: 26)
                            .background {
                                if camera.isAIEnabled {
                                    Capsule().fill(GSTheme.lakeGradient)
                                }
                            }
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 3.5)
                .frame(height: 32)
                .gsLiquidGlassCapsule(highlighted: camera.isProDrawerOpen)
            }
            .padding(.horizontal, 12)

            // 1b. 极简温控/省电护航与方向锁定微提示（零打扰）
            HStack(spacing: 6) {
                if governor.activePolicy.isThrottled, let badge = governor.activePolicy.throttleBadgeText {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(governor.thermalState == .serious || governor.thermalState == .critical ? Color.orange : GSTheme.lakeMist)
                            .frame(width: 5, height: 5)
                        Text(badge)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.88))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3.5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.6))
                }

                if orientationController.isOrientationLocked {
                    Button {
                        orientationController.toggleOrientationLock()
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.rotation")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(GSTheme.lakeMist)
                            Text(loc.t("方向已锁 · 点此解锁", en: "Locked · Tap", ja: "向き固定中"))
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.90))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3.5)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(GSTheme.lakeMist.opacity(0.36), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.94)))

            // 2. 单层灵动液态玻璃 AI 导演胶囊（纯净取景模式下自动隐去，把 100% 视野还给画面）
            if !settings.isZenViewfinderMode {
                if camera.isAIEnabled {
                    let fb = camera.feedback
                    let master = fb.activeMaster
                    let accent = fb.isOptimal ? GSTheme.lakeMist : GSTheme.lakePrimary

                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            Button(action: onOpenMasterLibrary) {
                                HStack(spacing: 4) {
                                    Image(systemName: activeManualTemplate?.domain.symbolName ?? "sparkles")
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text(master.localizedName)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .lineLimit(1)
                                }
                                .foregroundColor(accent)
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 3.5)
                                .background(accent.opacity(0.16))
                                .overlay(Capsule().stroke(accent.opacity(0.32), lineWidth: 0.6))
                                .clipShape(Capsule())
                            }

                            Text(fb.primaryHint)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.95))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)

                            if activeManualTemplate != nil {
                                Button {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                        isTemplateChecklistExpanded.toggle()
                                    }
                                    AcousticHapticEngine.shared.playDialTick()
                                } label: {
                                    Image(systemName: isTemplateChecklistExpanded ? "chevron.up.circle.fill" : "list.bullet.circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(GSTheme.lakeMist)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        isTemplateChecklistExpanded = false
                                    }
                                    camera.selectMaster(nil)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundColor(.white.opacity(0.62))
                                        .frame(width: 20, height: 20)
                                        .background(Color.white.opacity(0.08), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            ScoreBadgeView(score: fb.score, isOptimal: fb.isOptimal)
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, 7)
                        .padding(.vertical, 5.5)
                        .gsLiquidGlassCapsule(highlighted: fb.isOptimal || activeManualTemplate != nil, tintOpacity: 0.50, shadowRadius: 14)

                        // 已选中拍摄模板时，按需展开三步实拍口诀卡（机位 / 光线 / 构图 + 最佳光线）
                        if let tpl = activeManualTemplate, isTemplateChecklistExpanded {
                            templateGuidancePopover(for: tpl)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        // 仅在关键状态（锁定解锁 / 穿帮或高光告警 / 人像导演）时按需显现精炼微标签
                        statusMicroPill(for: fb)

                        // v6.0 / v7.0 专业实时光学遥测条（焦距 · ISO · 快门 · EV · 光学影调 · AI 全托管开关）
                        if settings.showOpticalTelemetry {
                            opticalTelemetryBar
                        }

                        // v6.0 AI 智拍副驾一键采纳导演胶囊（高置信度防抖，点一下秒切模式/焦段/曝光）
                        if let rec = camera.copilotRecommendation {
                            copilotActionPill(for: rec)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.horizontal, 16)
                    .animation(.easeOut(duration: 0.2), value: fb.primaryHint)
                    .onChange(of: camera.masterSelection) { newSelection in
                        if newSelection.isAuto {
                            isTemplateChecklistExpanded = false
                        }
                    }
                } else if settings.showOpticalTelemetry {
                    opticalTelemetryBar
                        .padding(.horizontal, 16)
                }
            }
        }
    }

    /// 模板专属实时三步实拍指引悬浮卡（v9.0 实时自动打勾通关：机位 / 光线 / 构图三步实时检核）
    private func templateGuidancePopover(for tpl: MasterStyle) -> some View {
        let fb = camera.feedback
        let posDone = fb.horizon.isLevel || fb.horizon.isTopDown || fb.zoomSuggestion == .none
        let lightDone = !fb.lighting.isBacklit && fb.lighting.overexposedRatio < 0.14 && fb.lighting.clutterEdges.isEmpty
        let frameDone = fb.isOptimal || fb.score >= 82
        let doneCount = (posDone ? 1 : 0) + (lightDone ? 1 : 0) + (frameDone ? 1 : 0)

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: tpl.domain.symbolName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text("\(tpl.domain.localizedTitle) · \(tpl.localizedName)")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                }
                Spacer()
                HStack(spacing: 4) {
                    Text(doneCount == 3
                         ? loc.t("3/3 完美成片", en: "3/3 READY", ja: "3/3 完璧")
                         : "\(doneCount)/3")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(doneCount == 3 ? GSTheme.deepInk : GSTheme.lakeMist)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(doneCount == 3 ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(GSTheme.lakePrimary.opacity(0.18)), in: Capsule())

                    Text("\(tpl.focalBadgeLabel) · \(tpl.preferredAspectRatio.rawValue)")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(GSTheme.lakeMist.opacity(0.82))
                        .lineLimit(1)
                }
            }

            Divider().background(Color.white.opacity(0.10))

            hudStepLine(label: loc.t("机位", en: "POS", ja: "位置"), text: tpl.cameraPositionTip, isDone: posDone)
            hudStepLine(label: loc.t("光线", en: "LIGHT", ja: "光線"), text: tpl.lightingTip, isDone: lightDone)
            hudStepLine(label: loc.t("构图", en: "FRAME", ja: "構図"), text: tpl.framingTip, isDone: frameDone)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .gsLiquidGlassCard(cornerRadius: 15, highlighted: doneCount == 3, tintOpacity: 0.62, shadowRadius: 12)
        .animation(.easeOut(duration: 0.22), value: doneCount)
    }

    private func hudStepLine(label: String, text: String, isDone: Bool) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(isDone ? GSTheme.lakeMist : .white.opacity(0.32))
                .padding(.top, 1.5)
            Text(label)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(isDone ? GSTheme.lakeMist : .white.opacity(0.66))
                .frame(width: 28, alignment: .leading)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(isDone ? .white.opacity(0.95) : .white.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 专业级实时光学遥测 HUD 条（极简液态玻璃 · 焦距/ISO/快门/EV + 高光暗部预警 + AI 全托管一键开关）
    private var opticalTelemetryBar: some View {
        let t = camera.opticalTelemetry
        let hiWarn = t.highlightClipRatio > 0.14
        let loWarn = t.shadowCrushRatio > 0.36

        return HStack(spacing: 7) {
            HStack(spacing: 6) {
                Text("\(t.equivalentFocalMM)mm")
                Text("·").foregroundColor(.white.opacity(0.32))
                Text("ISO \(t.iso)")
                Text("·").foregroundColor(.white.opacity(0.32))
                Text(t.shutterLabel)
                    .foregroundColor(t.isShakeWarning ? GSTheme.alertCoral : .white.opacity(0.86))
                Text("·").foregroundColor(.white.opacity(0.32))
                Text(String(format: "%+.1fEV", t.exposureBias))
                    .foregroundColor(abs(t.exposureBias) > 0.05 ? GSTheme.lakeMist : .white.opacity(0.86))
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .foregroundColor(.white.opacity(0.84))

            if hiWarn || loWarn || t.isShakeWarning {
                HStack(spacing: 3.5) {
                    if hiWarn {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 5, height: 5)
                    }
                    if loWarn {
                        Circle()
                            .fill(GSTheme.lakePrimary)
                            .frame(width: 5, height: 5)
                    }
                    if t.isShakeWarning {
                        Image(systemName: "hand.raised.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(GSTheme.alertCoral)
                    }
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.16))
                .frame(width: 0.7, height: 10)

            // v7.0 一键切换三档光学影调（光学自然 / 通透鲜明 / 纯净底片）
            Button {
                let all = OpticalRenderingProfile.allCases
                if let idx = all.firstIndex(of: settings.opticalRenderingProfile) {
                    settings.opticalRenderingProfile = all[(idx + 1) % all.count]
                }
                AcousticHapticEngine.shared.playDialTick()
            } label: {
                Text(settings.opticalRenderingProfile.localizedName)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(settings.opticalRenderingProfile == .pureNegative ? .white.opacity(0.75) : GSTheme.lakeMist)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
            }

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    camera.isAIAutopilotEnabled.toggle()
                }
                AcousticHapticEngine.shared.playDialTick()
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: camera.isAIAutopilotEnabled ? "bolt.shield.fill" : "bolt.shield")
                        .font(.system(size: 8.5, weight: .bold))
                    Text(loc.t("全托管", en: "AUTO+", ja: "自動+"))
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                }
                .foregroundColor(camera.isAIAutopilotEnabled ? GSTheme.deepInk : GSTheme.lakeMist.opacity(0.85))
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(camera.isAIAutopilotEnabled ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(GSTheme.smokedGlassBase.opacity(0.46), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.6))
    }

    /// AI 智拍副驾一键采纳导演胶囊
    private func copilotActionPill(for rec: AICopilotRecommendation) -> some View {
        HStack(spacing: 6) {
            Button {
                camera.applyCopilotRecommendation(rec)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: rec.symbolName)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(GSTheme.deepInk)
                        .frame(width: 20, height: 20)
                        .background(GSTheme.lakeGradient, in: Circle())

                    Text(rec.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.96))
                        .lineLimit(1)

                    if rec.action != .stabilizeHint {
                        Text(rec.badge)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(GSTheme.deepInk)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(GSTheme.lakeGradient, in: Capsule())
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                camera.dismissCopilotRecommendation()
                AcousticHapticEngine.shared.playDialTick()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.55))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 6)
        .padding(.trailing, 5)
        .padding(.vertical, 4.5)
        .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.58, shadowRadius: 12)
    }

    @ViewBuilder
    private func statusMicroPill(for fb: CompositionFeedback) -> some View {
        if camera.isAEAFLocked {
            Button {
                camera.unlockAEAF()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "lock.circle.fill")
                        .font(.system(size: 9.5, weight: .bold))
                    Text(loc.t("AE/AF 已锁定 · 轻点解锁", en: "AE/AF LOCKED ×", ja: "AE/AF ロック ×"))
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(GSTheme.deepInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(GSTheme.lakeGradient)
                .clipShape(Capsule())
                .shadow(color: GSTheme.lakePrimary.opacity(0.42), radius: 6)
            }
        } else if fb.isTargetLocked, let lockedName = fb.lockedTargetLabel {
            Button {
                camera.unlockTrackedTarget()
                AcousticHapticEngine.shared.playDialTick()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 8.5, weight: .bold))
                    Text(loc.t("已锁 \(lockedName) · 轻点解锁", en: "Locked: \(lockedName) ×", ja: "ロック: \(lockedName) ×"))
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(GSTheme.deepInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(GSTheme.lakeGradient)
                .clipShape(Capsule())
                .shadow(color: GSTheme.lakePrimary.opacity(0.38), radius: 6)
            }
        } else if !fb.lighting.clutterEdges.isEmpty {
            microInfoCapsule(
                icon: "exclamationmark.triangle.fill",
                text: loc.t("边缘穿帮", en: "Edge Clutter", ja: "端の映り込み"),
                detail: fb.secondaryHint,
                color: GSTheme.alertCoral
            )
        } else if fb.lighting.overexposedRatio > 0.14 {
            microInfoCapsule(
                icon: "sun.max.fill",
                text: loc.t("高光过曝", en: "Highlight Clip", ja: "白飛び注意"),
                detail: fb.secondaryHint,
                color: GSTheme.alertCoral
            )
        } else if fb.portraitPose.isActive, let secondary = fb.secondaryHint {
            microInfoCapsule(
                icon: "figure.stand",
                text: loc.t("人像导演", en: "Pose Director", ja: "人物ガイド"),
                detail: secondary,
                color: GSTheme.lakeMist
            )
        } else if !fb.detectedElements.isEmpty {
            HStack(spacing: 5) {
                Circle()
                    .fill(GSTheme.lakePrimary)
                    .frame(width: 4, height: 4)
                Text(fb.detectedElements.prefix(2).map(\.title).joined(separator: " · "))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(GSTheme.lakeMist.opacity(0.92))
                Text("·")
                    .foregroundColor(.white.opacity(0.28))
                Text(loc.t("双击主体死锁指引", en: "Double-tap to lock", ja: "ダブルタップで固定"))
                    .font(.system(size: 10, weight: .regular))
                    .foregroundColor(.white.opacity(0.76))
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3.5)
            .gsLiquidGlassCapsule(tintOpacity: 0.40, shadowRadius: 6)
        }
    }

    private func microInfoCapsule(icon: String, text: String, detail: String?, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(color)
            Text(text)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(color)
            if let detail {
                Text("·")
                    .foregroundColor(.white.opacity(0.28))
                Text(detail)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundColor(.white.opacity(0.82))
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3.5)
        .gsLiquidGlassCapsule(tintOpacity: 0.44, shadowRadius: 6)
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
    let isOptimal: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 1.8)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, score))) / 100.0)
                .stroke(
                    isOptimal ? GSTheme.lakeGradient : LinearGradient(colors: [GSTheme.lakePrimary, GSTheme.lakeMist], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: isOptimal ? GSTheme.lakeMist.opacity(0.7) : .clear, radius: 3)

            Text("\(score)")
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(isOptimal ? GSTheme.lakeMist : .white.opacity(0.95))
        }
        .frame(width: 26, height: 26)
    }
}
