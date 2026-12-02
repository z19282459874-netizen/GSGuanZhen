import SwiftUI

/// PRO 专业液态玻璃抽屉（清透浅湖蓝光学控制台）：
/// 集成 手动 M 档（EV/ISO/快门/对焦/白平衡）、32套 3D LUT 与胶片光学、专业辅助（峰值/斑马纹/直方图/自动快门/定时/48MP/ProRAW/机械快门声/多语言）
struct ProControlsDrawerView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var loc = LocalizationManager.shared
    var onOpenSettings: (() -> Void)? = nil
    @State private var activeTab: Int = 0

    private let shutterPresets: [(label: String, sec: Double)] = [
        ("1/2000", 1.0 / 2000.0),
        ("1/1000", 1.0 / 1000.0),
        ("1/500", 1.0 / 500.0),
        ("1/250", 1.0 / 250.0),
        ("1/120", 1.0 / 120.0),
        ("1/60", 1.0 / 60.0),
        ("1/30", 1.0 / 30.0),
        ("1/15", 1.0 / 15.0),
        ("1/4", 0.25)
    ]

    var body: some View {
        VStack(spacing: 11) {
            // 顶部极细液态拉手 + 分段选项卡 + 机型标识
            VStack(spacing: 8) {
                Capsule()
                    .fill(GSTheme.lakeMist.opacity(0.35))
                    .frame(width: 30, height: 3)

                HStack(spacing: 5) {
                    HStack(spacing: 3) {
                        tabButton(index: 0, title: loc.t("手动 M 档", en: "Manual", ja: "マニュアル"))
                        tabButton(index: 1, title: loc.t("LUT 胶片", en: "LUT & Film", ja: "LUT・光学"))
                        tabButton(index: 2, title: loc.t("专业辅助", en: "Pro Tools", ja: "プロ補助"))
                    }
                    .padding(3)
                    .background(Color.white.opacity(0.06))
                    .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.6))
                    .clipShape(Capsule())

                    Spacer()

                    Text(DeviceCapabilityManager.shared.marketingName)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(GSTheme.lakeMist.opacity(0.86))
                        .lineLimit(1)

                    if let onOpenSettings {
                        Button(action: onOpenSettings) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 11.5))
                                .foregroundColor(GSTheme.lakeMist)
                                .frame(width: 26, height: 26)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                    }
                }
            }

            if activeTab == 0 {
                manualModeControls
            } else if activeTab == 1 {
                lutAndOpticsControls
            } else {
                proToolsControls
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 9)
        .padding(.bottom, 13)
        .gsLiquidGlassCard(cornerRadius: 22, highlighted: true, tintOpacity: 0.58, shadowRadius: 18)
        .padding(.horizontal, 12)
    }

    private func tabButton(index: Int, title: String) -> some View {
        let selected = activeTab == index
        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                activeTab = index
            }
            AcousticHapticEngine.shared.playDialTick()
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: selected ? .bold : .medium))
                .foregroundColor(selected ? GSTheme.deepInk : .white.opacity(0.78))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background {
                    if selected {
                        Capsule().fill(GSTheme.lakeGradient)
                    }
                }
                .clipShape(Capsule())
        }
    }

    // MARK: - Tab 1: 手动 M 档（精密湖蓝光学滑杆 EV / ISO / S / MF / WB）

    private var manualModeControls: some View {
        VStack(spacing: 7) {
            // EV 曝光补偿
            HStack(spacing: 8) {
                Text("EV")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(GSTheme.lakeMist)
                    .frame(width: 26, alignment: .leading)

                GSOpticalSlider(
                    value: Binding(
                        get: { Double(camera.exposureBias) },
                        set: { camera.setExposureBias(Float($0)) }
                    ),
                    range: -2.0...2.0,
                    step: 0.1
                )

                Text(String(format: "%+.1f", camera.exposureBias))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))
                    .frame(width: 36, alignment: .trailing)

                Button(loc.t("重置", en: "AE", ja: "AE")) {
                    camera.resetAutoExposure()
                    AcousticHapticEngine.shared.playDialTick()
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(camera.isManualExposure ? GSTheme.lakeMist : .white.opacity(0.48))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.08))
                .overlay(Capsule().stroke(camera.isManualExposure ? GSTheme.lakeMist.opacity(0.45) : Color.white.opacity(0.10), lineWidth: 0.6))
                .clipShape(Capsule())
            }

            // ISO
            HStack(spacing: 8) {
                Text("ISO")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(camera.isManualExposure ? GSTheme.lakeMist : .white.opacity(0.70))
                    .frame(width: 26, alignment: .leading)

                GSOpticalSlider(
                    value: Binding(
                        get: { Double(camera.manualISO) },
                        set: { camera.applyManualExposure(iso: Float($0), shutterSeconds: camera.manualShutterSeconds) }
                    ),
                    range: Double(camera.minSupportedISO)...Double(max(camera.minSupportedISO + 100, camera.maxSupportedISO))
                )

                Text("\(Int(camera.manualISO))")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))
                    .frame(width: 36, alignment: .trailing)
            }

            // 快门速度预设刻度条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("S")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(GSTheme.lakeMist)
                        .frame(width: 18, alignment: .leading)

                    ForEach(shutterPresets, id: \.label) { item in
                        let sel = camera.isManualExposure && abs(camera.manualShutterSeconds - item.sec) < 0.0004
                        Button {
                            camera.applyManualExposure(iso: camera.manualISO, shutterSeconds: item.sec)
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(item.label)
                                .font(.system(size: 10, weight: sel ? .bold : .medium, design: .monospaced))
                                .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.82))
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 4.5)
                                .background {
                                    if sel {
                                        Capsule().fill(GSTheme.lakeGradient)
                                    } else {
                                        Capsule().fill(Color.white.opacity(0.07))
                                    }
                                }
                                .overlay(
                                    Capsule().stroke(sel ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.10), lineWidth: 0.6)
                                )
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            // 手动对焦 MF + 手动白平衡 WB
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Button {
                        if camera.isManualFocus { camera.resetAutoFocus() }
                        else { camera.applyManualFocus(lensPosition: camera.manualLensPosition) }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(camera.isManualFocus ? "MF" : "AF")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(camera.isManualFocus ? GSTheme.deepInk : GSTheme.lakeMist)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background {
                                if camera.isManualFocus {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.09))
                                }
                            }
                            .clipShape(Capsule())
                    }

                    GSOpticalSlider(
                        value: Binding(
                            get: { Double(camera.manualLensPosition) },
                            set: { camera.applyManualFocus(lensPosition: Float($0)) }
                        ),
                        range: 0...1,
                        tickCount: 11
                    )
                }

                HStack(spacing: 6) {
                    Button {
                        if camera.isManualWB { camera.resetAutoWhiteBalance() }
                        else { camera.applyManualWhiteBalance(kelvin: camera.manualWBKelvin) }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(camera.isManualWB ? "\(Int(camera.manualWBKelvin))K" : "AWB")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(camera.isManualWB ? GSTheme.deepInk : GSTheme.lakeMist)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background {
                                if camera.isManualWB {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.09))
                                }
                            }
                            .clipShape(Capsule())
                    }

                    GSOpticalSlider(
                        value: Binding(
                            get: { Double(camera.manualWBKelvin) },
                            set: { camera.applyManualWhiteBalance(kelvin: Float($0)) }
                        ),
                        range: 2800...8000,
                        step: 100,
                        tickCount: 11
                    )
                }
            }
        }
    }

    // MARK: - Tab 2: 32 套电影 3D LUT + 精密光学滑杆（颗粒/晕影/暗角）+ 4 款水印相框

    private var lutAndOpticsControls: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    let isNatural = camera.selectedLUTID == nil && !camera.isAutoFilmLookEnabled
                    Button {
                        camera.selectedLUTID = nil
                        camera.isAutoFilmLookEnabled = false
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(loc.t("原片自然", en: "Natural", ja: "ナチュラル"))
                            .font(.system(size: 10.5, weight: isNatural ? .bold : .medium))
                            .foregroundColor(isNatural ? GSTheme.deepInk : .white.opacity(0.82))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background {
                                if isNatural {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.07))
                                }
                            }
                            .overlay(Capsule().stroke(isNatural ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.10), lineWidth: 0.6))
                            .clipShape(Capsule())
                    }

                    let isAIAutoFilm = camera.selectedLUTID == nil && camera.isAutoFilmLookEnabled
                    Button {
                        camera.selectedLUTID = nil
                        camera.isAutoFilmLookEnabled = true
                        camera.isMasterToneEnabled = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(loc.t("AI 自动配片", en: "AI Auto Film", ja: "AI 自動配片"))
                                .font(.system(size: 10.5, weight: isAIAutoFilm ? .bold : .medium))
                        }
                        .foregroundColor(isAIAutoFilm ? GSTheme.deepInk : .white.opacity(0.82))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background {
                            if isAIAutoFilm {
                                Capsule().fill(GSTheme.lakeGradient)
                            } else {
                                Capsule().fill(Color.white.opacity(0.07))
                            }
                        }
                        .overlay(Capsule().stroke(isAIAutoFilm ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.10), lineWidth: 0.6))
                        .clipShape(Capsule())
                    }

                    ForEach(FilmLUTLibrary.allLUTs) { lut in
                        let sel = camera.selectedLUTID == lut.id
                        Button {
                            camera.selectedLUTID = lut.id
                            camera.isMasterToneEnabled = true
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(red: lut.swatchR, green: lut.swatchG, blue: lut.swatchB))
                                    .frame(width: 7.5, height: 7.5)
                                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 0.5))
                                Text(lut.localizedName)
                                    .font(.system(size: 10.5, weight: sel ? .bold : .medium))
                            }
                            .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.86))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background {
                                if sel {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.07))
                                }
                            }
                            .overlay(Capsule().stroke(sel ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.10), lineWidth: 0.6))
                            .clipShape(Capsule())
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                opticsMicroSlider(title: loc.t("颗粒", en: "Grain", ja: "粒子"), value: $camera.filmOptics.grainAmount)
                opticsMicroSlider(title: loc.t("晕影", en: "Halation", ja: "光暈"), value: $camera.filmOptics.halationAmount)
                opticsMicroSlider(title: loc.t("暗角", en: "Vignette", ja: "暗角"), value: $camera.filmOptics.vignetteAmount)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text(loc.t("画框", en: "Frame", ja: "枠"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.55))

                    ForEach(WatermarkFrameStyle.allCases) { frame in
                        let sel = camera.watermarkStyle == frame
                        Button {
                            camera.watermarkStyle = frame
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(frame.localizedName)
                                .font(.system(size: 10.5, weight: sel ? .bold : .medium))
                                .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.82))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(sel ? Color.white : Color.white.opacity(0.07))
                                .overlay(Capsule().stroke(sel ? Color.white.opacity(0.9) : Color.white.opacity(0.12), lineWidth: 0.6))
                                .clipShape(Capsule())
                        }
                    }
                }
            }
        }
    }

    private func opticsMicroSlider(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.72))
                Spacer()
                Text("\(Int(value.wrappedValue * 100))%")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(GSTheme.lakeMist)
            }
            GSOpticalSlider(value: value, range: 0...1, tickCount: 9)
        }
    }

    // MARK: - Tab 3: 专业辅助（峰值 / 斑马纹 / 直方图 / 自动快门 / 定时 / 48MP / ProRAW / 快门声 / 多语言）

    private var proToolsControls: some View {
        let caps = DeviceCapabilityManager.shared
        return VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    toggleChip(
                        title: loc.t("对焦峰值", en: "Peaking", ja: "ピーキング"),
                        symbol: "scope",
                        isOn: camera.isFocusPeakingEnabled
                    ) { camera.isFocusPeakingEnabled.toggle() }

                    toggleChip(
                        title: loc.t("过曝斑马纹", en: "Zebra", ja: "ゼブラ"),
                        symbol: "sun.max.fill",
                        isOn: camera.isZebraEnabled
                    ) { camera.isZebraEnabled.toggle() }

                    toggleChip(
                        title: loc.t("直方图", en: "Histogram", ja: "ヒストグラム"),
                        symbol: "chart.bar.fill",
                        isOn: camera.isHistogramVisible
                    ) { camera.isHistogramVisible.toggle() }

                    toggleChip(
                        title: loc.t("自动快门 0.6s", en: "Auto Shutter", ja: "自動シャッター"),
                        symbol: "camera.metering.center.weighted",
                        isOn: camera.isAutoShutterEnabled
                    ) { camera.isAutoShutterEnabled.toggle() }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    toggleChip(
                        title: loc.t("定时 \(camera.selfTimerMode.label)", en: "Timer \(camera.selfTimerMode.label)", ja: "タイマー \(camera.selfTimerMode.label)"),
                        symbol: "timer",
                        isOn: camera.selfTimerMode != .off
                    ) { camera.selfTimerMode = camera.selfTimerMode.next }

                    toggleChip(
                        title: camera.shutterSound.localizedName,
                        symbol: camera.shutterSound.symbolName,
                        isOn: camera.shutterSound != .silent
                    ) {
                        camera.shutterSound = camera.shutterSound.next
                        AcousticHapticEngine.shared.playShutter(profile: camera.shutterSound)
                    }

                    if caps.supports48MP {
                        toggleChip(title: "48MP", symbol: "4k.tv", isOn: camera.isHighRes48MPEnabled) {
                            camera.isHighRes48MPEnabled.toggle()
                        }
                    }

                    if caps.supportsProRAW {
                        toggleChip(title: "ProRAW", symbol: "camera.aperture", isOn: camera.isProRAWEnabled) {
                            camera.isProRAWEnabled.toggle()
                        }
                    }

                    toggleChip(
                        title: loc.selectedLanguage.displayLabel,
                        symbol: "globe",
                        isOn: true
                    ) {
                        loc.cycleLanguage()
                    }
                }
            }

            if caps.isCameraControlAvailable {
                HStack(spacing: 6) {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text(loc.t(
                        "已联动 \(caps.marketingName) 侧边相机控制键（轻按变焦 · 双轻按切 EV / 构图 / 胶片）",
                        en: "\(caps.marketingName) Camera Control Linked (Zoom · EV · Composition · Film)",
                        ja: "\(caps.marketingName) カメラコントロール連動中"
                    ))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
                    Spacer()
                }
                .padding(.top, 2)
            }
        }
    }

    private func toggleChip(title: String, symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            AcousticHapticEngine.shared.playDialTick()
        } label: {
            HStack(spacing: 4.5) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: isOn ? .bold : .medium))
            }
            .foregroundColor(isOn ? GSTheme.deepInk : .white.opacity(0.84))
            .padding(.horizontal, 10.5)
            .padding(.vertical, 6)
            .background {
                if isOn {
                    Capsule().fill(GSTheme.lakeGradient)
                } else {
                    Capsule().fill(Color.white.opacity(0.08))
                }
            }
            .overlay(
                Capsule().stroke(isOn ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.12), lineWidth: 0.65)
            )
            .clipShape(Capsule())
        }
    }
}

/// 液态玻璃清透浅湖蓝 32 通道实时亮度直方图（独立订阅 TrackingOverlayStore，0 主页重绘开销）
struct LiveHistogramView: View {
    @ObservedObject var store: TrackingOverlayStore

    var body: some View {
        Canvas { ctx, size in
            let bins = store.histogramBins
            guard bins.count >= 4 else { return }

            // 极细 1/3 与 2/3 曝光参考竖线
            for frac in [0.25, 0.5, 0.75] as [CGFloat] {
                var guide = Path()
                guide.move(to: CGPoint(x: size.width * frac, y: 2))
                guide.addLine(to: CGPoint(x: size.width * frac, y: size.height))
                ctx.stroke(guide, with: .color(Color.white.opacity(0.08)), lineWidth: 0.6)
            }

            var fillPath = Path()
            fillPath.move(to: CGPoint(x: 0, y: size.height))
            for (idx, val) in bins.enumerated() {
                let x = CGFloat(idx) / CGFloat(bins.count - 1) * size.width
                let y = size.height - CGFloat(max(0.04, min(1.0, val))) * (size.height - 4)
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.closeSubpath()

            ctx.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [GSTheme.lakeMist.opacity(0.55), GSTheme.lakePrimary.opacity(0.08)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            var strokePath = Path()
            for (idx, val) in bins.enumerated() {
                let x = CGFloat(idx) / CGFloat(bins.count - 1) * size.width
                let y = size.height - CGFloat(max(0.04, min(1.0, val))) * (size.height - 4)
                if idx == 0 { strokePath.move(to: CGPoint(x: x, y: y)) }
                else { strokePath.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.stroke(strokePath, with: .color(GSTheme.lakeMist.opacity(0.95)), lineWidth: 1.2)
        }
        .frame(width: 100, height: 38)
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .gsLiquidGlassCard(cornerRadius: 11, highlighted: false, tintOpacity: 0.54, shadowRadius: 8)
    }
}
