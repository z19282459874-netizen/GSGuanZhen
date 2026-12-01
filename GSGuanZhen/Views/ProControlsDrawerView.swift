import SwiftUI

/// PRO 专业双层抽屉（默认收起保持纯净冰川极简，轻点顶栏 PRO 顺滑展开）：
/// 集成 手动 M 档（EV/ISO/快门/对焦/白平衡）、32套 3D LUT 与胶片光学、专业辅助（峰值/斑马纹/直方图/自动快门/定时/48MP/ProRAW/机械快门声/多语言）
struct ProControlsDrawerView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var loc = LocalizationManager.shared
    @State private var activeTab: Int = 0

    private let iceBlue = Color(red: 0.44, green: 0.82, blue: 1.00)
    private let deepInk = Color(red: 0.04, green: 0.10, blue: 0.18)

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
        VStack(spacing: 10) {
            // 顶部选项卡 + 智能识别机型标识
            HStack(spacing: 6) {
                tabButton(index: 0, title: loc.t("手动 M 档", en: "Manual", ja: "マニュアル"))
                tabButton(index: 1, title: loc.t("LUT 胶片", en: "LUT & Film", ja: "LUT・光学"))
                tabButton(index: 2, title: loc.t("专业辅助", en: "Pro Tools", ja: "プロ補助"))

                Spacer()

                Text(DeviceCapabilityManager.shared.marketingName)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(iceBlue.opacity(0.85))
                    .lineLimit(1)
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
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(iceBlue.opacity(0.28), lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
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
                .font(.system(size: 11, weight: selected ? .bold : .medium))
                .foregroundColor(selected ? deepInk : .white.opacity(0.78))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected ? iceBlue : Color.white.opacity(0.08))
                .clipShape(Capsule())
        }
    }

    // MARK: - Tab 1: 手动 M 档（EV / ISO / 快门速度 / 手动对焦 MF / 色温 WB）

    private var manualModeControls: some View {
        VStack(spacing: 8) {
            // EV 曝光补偿
            HStack(spacing: 8) {
                Text("EV")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(iceBlue)
                    .frame(width: 28, alignment: .leading)

                Slider(
                    value: Binding(
                        get: { Double(camera.exposureBias) },
                        set: { camera.setExposureBias(Float($0)) }
                    ),
                    in: -2.0...2.0,
                    step: 0.1
                )
                .tint(iceBlue)

                Text(String(format: "%+.1f", camera.exposureBias))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(width: 38, alignment: .trailing)

                Button(loc.t("重置", en: "AE", ja: "AE")) {
                    camera.resetAutoExposure()
                }
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(camera.isManualExposure ? iceBlue : .white.opacity(0.5))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
            }

            // ISO + 手动快门速度
            HStack(spacing: 8) {
                Text("ISO")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(camera.isManualExposure ? iceBlue : .white.opacity(0.7))
                    .frame(width: 28, alignment: .leading)

                Slider(
                    value: Binding(
                        get: { Double(camera.manualISO) },
                        set: { camera.applyManualExposure(iso: Float($0), shutterSeconds: camera.manualShutterSeconds) }
                    ),
                    in: Double(camera.minSupportedISO)...Double(max(camera.minSupportedISO + 100, camera.maxSupportedISO))
                )
                .tint(iceBlue)

                Text("\(Int(camera.manualISO))")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(width: 38, alignment: .trailing)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("S")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(iceBlue)
                        .frame(width: 18, alignment: .leading)
                    ForEach(shutterPresets, id: \.label) { item in
                        let sel = camera.isManualExposure && abs(camera.manualShutterSeconds - item.sec) < 0.0004
                        Button {
                            camera.applyManualExposure(iso: camera.manualISO, shutterSeconds: item.sec)
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(item.label)
                                .font(.system(size: 10, weight: sel ? .bold : .medium, design: .monospaced))
                                .foregroundColor(sel ? deepInk : .white.opacity(0.8))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(sel ? iceBlue : Color.white.opacity(0.08))
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            // 手动对焦 MF + 手动白平衡 WB
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Button {
                        if camera.isManualFocus { camera.resetAutoFocus() }
                        else { camera.applyManualFocus(lensPosition: camera.manualLensPosition) }
                    } label: {
                        Text(camera.isManualFocus ? "MF" : "AF")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(camera.isManualFocus ? deepInk : iceBlue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(camera.isManualFocus ? iceBlue : Color.white.opacity(0.10))
                            .clipShape(Capsule())
                    }
                    Slider(
                        value: Binding(
                            get: { Double(camera.manualLensPosition) },
                            set: { camera.applyManualFocus(lensPosition: Float($0)) }
                        ),
                        in: 0...1
                    )
                    .tint(iceBlue)
                }

                HStack(spacing: 6) {
                    Button {
                        if camera.isManualWB { camera.resetAutoWhiteBalance() }
                        else { camera.applyManualWhiteBalance(kelvin: camera.manualWBKelvin) }
                    } label: {
                        Text(camera.isManualWB ? "\(Int(camera.manualWBKelvin))K" : "AWB")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(camera.isManualWB ? deepInk : iceBlue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(camera.isManualWB ? iceBlue : Color.white.opacity(0.10))
                            .clipShape(Capsule())
                    }
                    Slider(
                        value: Binding(
                            get: { Double(camera.manualWBKelvin) },
                            set: { camera.applyManualWhiteBalance(kelvin: Float($0)) }
                        ),
                        in: 2800...8000,
                        step: 100
                    )
                    .tint(iceBlue)
                }
            }
        }
    }

    // MARK: - Tab 2: 32 套电影 3D LUT + 真实银盐颗粒/光晕/暗角 + 4 款水印相框

    private var lutAndOpticsControls: some View {
        VStack(spacing: 9) {
            // 32 套电影 3D LUT 快速选择条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    Button {
                        camera.selectedLUTID = nil
                    } label: {
                        Text(loc.t("跟随大师", en: "Auto Master", ja: "巨匠連動"))
                            .font(.system(size: 10.5, weight: camera.selectedLUTID == nil ? .bold : .medium))
                            .foregroundColor(camera.selectedLUTID == nil ? deepInk : .white.opacity(0.8))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(camera.selectedLUTID == nil ? iceBlue : Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }

                    ForEach(FilmLUTLibrary.allLUTs) { lut in
                        let sel = camera.selectedLUTID == lut.id
                        Button {
                            camera.selectedLUTID = lut.id
                            camera.isMasterToneEnabled = true
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(Color(red: lut.swatchR, green: lut.swatchG, blue: lut.swatchB))
                                    .frame(width: 7, height: 7)
                                Text(lut.localizedName)
                                    .font(.system(size: 10.5, weight: sel ? .bold : .medium))
                            }
                            .foregroundColor(sel ? deepInk : .white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(sel ? iceBlue : Color.white.opacity(0.08))
                            .clipShape(Capsule())
                        }
                    }
                }
            }

            // 银盐颗粒 + 高光晕影 + 光学暗角微调滑块
            HStack(spacing: 10) {
                opticsMicroSlider(title: loc.t("颗粒", en: "Grain", ja: "粒子"), value: $camera.filmOptics.grainAmount)
                opticsMicroSlider(title: loc.t("晕影", en: "Halation", ja: "光暈"), value: $camera.filmOptics.halationAmount)
                opticsMicroSlider(title: loc.t("暗角", en: "Vignette", ja: "暗角"), value: $camera.filmOptics.vignetteAmount)
            }

            // 4 款高定水印相框快速切换
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text(loc.t("相框", en: "Frame", ja: "枠"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.6))
                    ForEach(WatermarkFrameStyle.allCases) { frame in
                        let sel = camera.watermarkStyle == frame
                        Button {
                            camera.watermarkStyle = frame
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(frame.localizedName)
                                .font(.system(size: 10.5, weight: sel ? .bold : .medium))
                                .foregroundColor(sel ? deepInk : .white.opacity(0.82))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(sel ? .white : Color.white.opacity(0.08))
                                .clipShape(Capsule())
                        }
                    }
                }
            }
        }
    }

    private func opticsMicroSlider(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack {
                Text(title).font(.system(size: 9.5, weight: .semibold)).foregroundColor(.white.opacity(0.7))
                Spacer()
                Text("\(Int(value.wrappedValue * 100))%")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(iceBlue)
            }
            Slider(value: value, in: 0...1).tint(iceBlue)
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
                    // 定时自拍
                    toggleChip(
                        title: loc.t("定时 \(camera.selfTimerMode.label)", en: "Timer \(camera.selfTimerMode.label)", ja: "タイマー \(camera.selfTimerMode.label)"),
                        symbol: "timer",
                        isOn: camera.selfTimerMode != .off
                    ) { camera.selfTimerMode = camera.selfTimerMode.next }

                    // 机械快门音效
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

                    // 中/英/日一键语言切换
                    toggleChip(
                        title: "🌐 \(loc.selectedLanguage.displayLabel)",
                        symbol: "globe",
                        isOn: true
                    ) {
                        loc.cycleLanguage()
                    }
                }
            }

            if caps.isCameraControlAvailable {
                HStack(spacing: 5) {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 10))
                        .foregroundColor(iceBlue)
                    Text(loc.t(
                        "已联动 \(caps.marketingName) 侧边相机控制键（轻按变焦 · 双轻按切 EV / 大师 / LUT）",
                        en: "\(caps.marketingName) Camera Control Linked (Zoom · EV · Master · LUT)",
                        ja: "\(caps.marketingName) カメラコントロール連動中"
                    ))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
                    Spacer()
                }
            }
        }
    }

    private func toggleChip(title: String, symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            AcousticHapticEngine.shared.playDialTick()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: isOn ? .bold : .medium))
            }
            .foregroundColor(isOn ? deepInk : .white.opacity(0.84))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isOn ? iceBlue : Color.white.opacity(0.09))
            .clipShape(Capsule())
        }
    }
}

/// 极简通透冰川蓝 32 通道实时亮度直方图（独立订阅 TrackingOverlayStore，0 主页重绘开销）
struct LiveHistogramView: View {
    @ObservedObject var store: TrackingOverlayStore
    private let iceBlue = Color(red: 0.44, green: 0.86, blue: 1.00)

    var body: some View {
        Canvas { ctx, size in
            let bins = store.histogramBins
            guard bins.count >= 4 else { return }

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
                    Gradient(colors: [iceBlue.opacity(0.55), iceBlue.opacity(0.10)]),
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
            ctx.stroke(strokePath, with: .color(iceBlue.opacity(0.95)), lineWidth: 1.1)
        }
        .frame(width: 96, height: 36)
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.45))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(iceBlue.opacity(0.35), lineWidth: 0.6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
