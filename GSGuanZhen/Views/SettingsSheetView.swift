import SwiftUI

/// GS 观帧 / GS Frame v4.2 完整相机设置中心（清透浅湖蓝 × 液态玻璃分组面板）
struct SettingsSheetView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var settings = AppSettingsStore.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var governor = ThermalPerformanceGovernor.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                ScrollView {
                    VStack(spacing: 14) {
                        // 1. 取景器与实时光学
                        settingsSection(title: loc.t("取景与实时光学", en: "Viewfinder & Optics", ja: "ファインダー・光学")) {
                            toggleRow(
                                icon: "cube.transparent",
                                title: loc.t("Metal 真 3D LUT 所见即所得取景", en: "Real-Time Metal 3D LUT Preview", ja: "Metal リアルタイム 3D LUT"),
                                subtitle: loc.t("GPU 60fps 实时套用 33³ 胶片 LUT，取景即成片", en: "Live 60fps GPU 33³ film LUT rendering", ja: "GPU 60fps で撮影と同じ色味を表示"),
                                isOn: $settings.isMetalLUTPreviewEnabled
                            )
                            dividerLine
                            toggleRow(
                                icon: "arrow.left.and.right.righttriangle.left.righttriangle.right",
                                title: loc.t("前置镜头自拍镜像", en: "Mirror Front Camera", ja: "フロントカメラ反転"),
                                subtitle: loc.t("成片保持与取景器一致的左右方向", en: "Save selfies exactly as previewed", ja: "プレビューと同じ向きで保存"),
                                isOn: $settings.mirrorFrontCamera
                            )
                            dividerLine
                            toggleRow(
                                icon: "square.grid.2x2.fill",
                                title: loc.t("套用模板时同步推荐参数", en: "Sync Template Optics & Film", ja: "テンプレート推奨設定を連動"),
                                subtitle: loc.t("选中拍摄模板时自动联动焦段、画幅、模式与推荐胶片（随时可手动改回）", en: "Auto-applies recommended zoom, aspect, mode & LUT (freely adjustable)", ja: "推奨焦点距離・比率・モード・LUTを連動（後から変更可）"),
                                isOn: $settings.syncTemplateParameters
                            )
                            dividerLine
                            toggleRow(
                                icon: "chart.bar.xaxis",
                                title: loc.t("实时 32 通道亮度直方图", en: "Live 32-Bin Luminance Histogram", ja: "リアルタイム輝度ヒストグラム"),
                                subtitle: nil,
                                isOn: $camera.isHistogramVisible
                            )
                            dividerLine
                            toggleRow(
                                icon: "gauge.with.dots.needle.67percent",
                                title: loc.t("实时光学遥测 HUD", en: "Pro Live Optical Telemetry", ja: "リアルタイム光学テレメトリ"),
                                subtitle: loc.t("顶部实时显示等效焦距、ISO、快门、EV 与高光/防抖预警", en: "Shows live focal mm, ISO, shutter, EV & clip/shake alerts", ja: "焦点距離・ISO・シャッター・露出と警告を表示"),
                                isOn: $settings.showOpticalTelemetry
                            )
                            dividerLine
                            toggleRow(
                                icon: "bolt.shield.fill",
                                title: loc.t("AI 全托管高光保护", en: "AI Auto-Pilot EV Protection", ja: "AI オートパイロット露出保護"),
                                subtitle: loc.t("自动压制逆光与高光过曝，智能守护暗部与防糊片", en: "Automatically protects highlights & balances backlit scenes", ja: "逆光・白飛びを自動で抑制"),
                                isOn: $camera.isAIAutopilotEnabled
                            )
                        }

                        // 1b. v7.0 大师光学画质与色彩科学
                        settingsSection(title: loc.t("大师光学与色彩科学", en: "Master Optics & Color Science", ja: "光学画質・カラーサイエンス")) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "camera.aperture")
                                        .font(.system(size: 13))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("成片光学渲染影调", en: "Optical Rendering Profile", ja: "光学レンダリング"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                Picker("", selection: $settings.opticalRenderingProfile) {
                                    ForEach(OpticalRenderingProfile.allCases) { prof in
                                        Text(prof.localizedName).tag(prof)
                                    }
                                }
                                .pickerStyle(.segmented)
                                Text(settings.opticalRenderingProfile.localizedSubtitle)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.62))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            dividerLine
                            toggleRow(
                                icon: "face.smiling",
                                title: loc.t("人像肤色智能保护", en: "Portrait Skin-Tone Protection", ja: "人物肌色プロテクト"),
                                subtitle: loc.t("套用浓郁电影 LUT 时自动守护自然健康肤色，防止偏青发橘", en: "Preserves natural skin hues under stylized cinema LUTs", ja: "シネマLUT適用時に自然な肌色を保護"),
                                isOn: $settings.isSkinToneProtectionEnabled
                            )
                            dividerLine
                            toggleRow(
                                icon: "moon.stars",
                                title: loc.t("高 ISO 暗部智能降噪", en: "High-ISO Shadow Chroma Denoise", ja: "高ISO暗部ノイズ低減"),
                                subtitle: loc.t("仅抑制夜景暗部彩噪并完整保留明亮细节纹理", en: "Cleans dark shadow noise while keeping highlight texture sharp", ja: "暗部ノイズのみを低減しディテールを保持"),
                                isOn: $settings.isAutoShadowDenoiseEnabled
                            )
                            dividerLine
                            toggleRow(
                                icon: "viewfinder",
                                title: loc.t("纯净取景模式（Zen Viewfinder）", en: "Zen Clean Viewfinder Mode", ja: "ピュアファインダーモード"),
                                subtitle: loc.t("隐藏非必要信息胶囊与底部胶片条，专注纯粹光学取景", en: "Hides extra HUD pills & strips for distraction-free framing", ja: "余分な表示を隠し撮影に集中"),
                                isOn: $settings.isZenViewfinderMode
                            )
                        }

                        // 2. 成片编码与相册存储
                        settingsSection(title: loc.t("成片与相册存储", en: "Capture & Storage", ja: "保存とフォーマット")) {
                            toggleRow(
                                icon: "photo.on.rectangle.angled",
                                title: loc.t("系统相册同时保留无滤镜原图", en: "Keep Unfiltered Original in Photos", ja: "フィルターなしの元画像も保存"),
                                subtitle: loc.t("默认仅存 1 张调色成片，开启后每次多存 1 张原片", en: "Off by default; saves both graded and raw copy when on", ja: "オンにすると元画像も同時に保存"),
                                isOn: $settings.saveOriginalCopy
                            )
                            dividerLine
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "doc.badge.gearshape")
                                        .font(.system(size: 13))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("照片编码格式", en: "Capture Format", ja: "画像フォーマット"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                Picker("", selection: $settings.captureFormat) {
                                    ForEach(PhotoCaptureFormat.allCases) { fmt in
                                        Text(fmt.localizedName).tag(fmt)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                            dividerLine
                            HStack {
                                Image(systemName: "rectangle.inset.filled")
                                    .font(.system(size: 13))
                                    .foregroundColor(GSTheme.lakeMist)
                                Text(loc.t("默认高定水印相框", en: "Default Watermark Frame", ja: "デフォルト透かし枠"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.94))
                                Spacer()
                                Menu {
                                    ForEach(WatermarkFrameStyle.allCases) { style in
                                        Button(style.localizedName) {
                                            camera.watermarkStyle = style
                                            AcousticHapticEngine.shared.playDialTick()
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(camera.watermarkStyle.localizedName)
                                            .font(.system(size: 12, weight: .semibold))
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 9))
                                    }
                                    .foregroundColor(GSTheme.lakeMist)
                                }
                            }
                        }

                        // 3. 冰芯性能与温控引擎
                        settingsSection(title: loc.t("性能与温控平衡", en: "Performance & Thermal Balance", ja: "性能・温度バランス")) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "thermometer.snowflake")
                                        .font(.system(size: 13))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("调度档位", en: "Performance Profile", ja: "パフォーマンス設定"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                    Spacer()
                                    Text(governor.localizedThermalTitle)
                                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                        .foregroundColor(governor.activePolicy.isThrottled ? .orange : GSTheme.lakeMist)
                                }

                                Picker("", selection: $settings.performanceMode) {
                                    ForEach(PerformanceMode.allCases) { mode in
                                        Text(mode.localizedName).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)

                                Text(settings.performanceMode.localizedSubtitle)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.62))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            dividerLine
                            HStack(spacing: 8) {
                                Label(governor.activePolicy.primaryTrack.localizedLabel, systemImage: "cpu")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(GSTheme.lakeMist)
                                Spacer()
                                Text("LUT \(governor.activePolicy.preferMetal65LUT ? "65³" : "33³") · HUD \(Int(governor.activePolicy.overlayTargetFPS))Hz")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.72))
                            }
                        }

                        // 4. AI 视觉与防抖引擎
                        settingsSection(title: loc.t("AI 感知与追踪引擎", en: "AI Perception & Tracking", ja: "AI 認識・トラッキング")) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "scope")
                                        .font(.system(size: 13))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("AI 指示点追踪灵敏度", en: "AI Tracker Sensitivity", ja: "AI トラッキング感度"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                Picker("", selection: $settings.aiSensitivity) {
                                    ForEach(AITrackingSensitivity.allCases) { sens in
                                        Text(sens.localizedName).tag(sens)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                            dividerLine
                            HStack(spacing: 6) {
                                let yoloName: String = {
                                    switch governor.activePolicy.detectorTrack {
                                    case .ultra: return "YOLO11x"
                                    case .pro: return "YOLO11m"
                                    case .lite: return "YOLO11n"
                                    }
                                }()
                                modelStatusPill(name: yoloName, ready: camera.isYOLOLoaded)
                                modelStatusPill(name: "DINOv2", ready: VisualReIDEngine.shared.isLoaded)
                                modelStatusPill(name: "DeepLab", ready: camera.isDeepLabLoaded)
                                Spacer()
                                Text(DeviceCapabilityManager.shared.marketingName)
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.62))
                                    .lineLimit(1)
                            }
                        }

                        // 4. 声学、触觉与全球语言
                        settingsSection(title: loc.t("声学、触觉与语言", en: "Acoustics, Haptics & Language", ja: "サウンド・触覚・言語")) {
                            HStack {
                                Image(systemName: "speaker.wave.2")
                                    .font(.system(size: 13))
                                    .foregroundColor(GSTheme.lakeMist)
                                Text(loc.t("机械快门声学预设", en: "Mechanical Shutter Sound", ja: "シャッター音"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.94))
                                Spacer()
                                Menu {
                                    ForEach(ShutterSoundProfile.allCases) { profile in
                                        Button(profile.localizedName) {
                                            camera.shutterSound = profile
                                            AcousticHapticEngine.shared.playShutter(profile: profile)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(camera.shutterSound.localizedName)
                                            .font(.system(size: 12, weight: .semibold))
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 9))
                                    }
                                    .foregroundColor(GSTheme.lakeMist)
                                }
                            }
                            dividerLine
                            toggleRow(
                                icon: "iphone.radiowaves.left.and.right",
                                title: loc.t("CoreHaptics 精密触觉反馈", en: "Precision Haptic Feedback", ja: "精密触覚フィードバック"),
                                subtitle: nil,
                                isOn: $settings.hapticsEnabled
                            )
                            dividerLine
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "globe")
                                        .font(.system(size: 13))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("界面语言", en: "Interface Language", ja: "表示言語"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.94))
                                }
                                Picker("", selection: $loc.selectedLanguage) {
                                    ForEach(AppLanguage.allCases) { lang in
                                        Text(lang.displayLabel).tag(lang)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        // 5. 关于与开源信息
                        VStack(spacing: 6) {
                            let appVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "7.0.0"
                            let appBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "15"
                            Text("\(loc.brandName) · v\(appVer) (Build \(appBuild))")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(GSTheme.lakeMist.opacity(0.9))
                            Text(loc.t("100% 端侧离线计算摄影 · 零隐私上传", en: "100% On-Device Computational Photography · Zero Cloud Uploads", ja: "100% オンデバイス計算写真 · プライバシー保護"))
                                .font(.system(size: 10.5))
                                .foregroundColor(.white.opacity(0.54))
                            if let url = URL(string: "https://github.com/z19282459874-netizen/GSGuanZhen") {
                                Link("github.com/z19282459874-netizen/GSGuanZhen", destination: url)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(GSTheme.lakePrimary)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(.vertical, 10)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 26)
                }
            }
            .navigationTitle(loc.t("相机设置中心", en: "Camera Settings", ja: "カメラ設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("完成", en: "Done", ja: "完了")) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(GSTheme.lakeMist)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(GSTheme.lakeMist.opacity(0.88))
                .padding(.leading, 4)

            VStack(spacing: 11) {
                content()
            }
            .padding(14)
            .gsLiquidGlassCard(cornerRadius: 18, highlighted: false, tintOpacity: 0.48, shadowRadius: 12)
        }
    }

    private func toggleRow(icon: String, title: String, subtitle: String?, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 13.5))
                    .foregroundColor(GSTheme.lakeMist)
                    .frame(width: 18)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.94))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.56))
                    }
                }
            }
        }
        .tint(GSTheme.lakePrimary)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 0.6)
    }

    private func modelStatusPill(name: String, ready: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ready ? GSTheme.lakeMist : Color.orange)
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.88))
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.07))
        .clipShape(Capsule())
    }
}
