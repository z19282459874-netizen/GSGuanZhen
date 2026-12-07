import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraManager()
    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var settings = AppSettingsStore.shared
    @ObservedObject private var orientationController = OrientationController.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var focusPoint: CGPoint?
    @State private var focusHideWorkItem: DispatchWorkItem?
    @State private var isDraggingFocusEV = false
    @State private var dragStartEV: Float = 0.0

    @State private var showShutterFlash = false
    @State private var showFilmRollSheet = false
    @State private var showDarkroomSheet = false
    @State private var darkroomInitialImage: UIImage? = nil
    @State private var showMasterLibrary = false
    @State private var showRecipeSheet = false
    @State private var showSettingsSheet = false
    @State private var pinchStartZoom: CGFloat = 1.0

    @State private var showLaunchCurtain = true
    @State private var isResumingFromBackground = false
    @State private var showQuickLUTIntensitySlider = false
    @State private var showPrecisionDial = false
    @State private var precisionDialParam: PrecisionDialWheel.DialParameter = .ev

    private var isAnyOverlayOpen: Bool {
        showFilmRollSheet || showDarkroomSheet || showMasterLibrary || showRecipeSheet || showSettingsSheet
    }

    var body: some View {
        ZStack {
            // 与 LaunchBackground (#070A0F) 完全一致，杜绝任何黑屏跳变
            Color(red: 0.027, green: 0.039, blue: 0.059)
                .ignoresSafeArea()

            if camera.authorizationDenied {
                permissionDeniedView
            } else {
                cameraInterfaceView
            }

            // 后台切回前台柔光液态玻璃衔接（首帧就绪立即淡出，永不闪黑）
            if isResumingFromBackground && !camera.isFirstFrameReady && !showLaunchCurtain {
                ResumeGlassCurtainView()
                    .transition(.opacity)
            }

            // 极简瑞士 GS 观帧 0.5s 光学光圈品牌启幕帘（首帧已在后台并行就绪）
            if showLaunchCurtain {
                GSLaunchCurtainView(isFirstFrameReady: camera.isFirstFrameReady) {
                    showLaunchCurtain = false
                }
                .zIndex(99)
            }
        }
        .onAppear {
            camera.onShutterFired = {
                triggerFlashEffect()
            }
            camera.start()
        }
        .onDisappear {
            camera.stop()
        }
        .onChange(of: scenePhase) { newPhase in
            switch newPhase {
            case .background:
                isResumingFromBackground = true
                camera.stop()
            case .active:
                if isResumingFromBackground {
                    camera.start()
                }
            default:
                break
            }
        }
        .onChange(of: camera.isFirstFrameReady) { ready in
            if ready && isResumingFromBackground {
                withAnimation(.easeOut(duration: 0.24)) {
                    isResumingFromBackground = false
                }
            }
        }
        .onChange(of: isAnyOverlayOpen) { open in
            camera.setOverlayPaused(open)
        }
        .sheet(isPresented: $showFilmRollSheet) {
            FilmRollGalleryView { selectedImage in
                darkroomInitialImage = selectedImage ?? camera.lastCapturedImage
                showDarkroomSheet = true
            }
        }
        .sheet(isPresented: $showDarkroomSheet) {
            AIDarkroomView(initialImage: darkroomInitialImage ?? camera.lastCapturedImage)
        }
        .sheet(isPresented: $showMasterLibrary) {
            MasterLibrarySheet(camera: camera, onOpenFullRecipes: {
                showRecipeSheet = true
            })
        }
        .sheet(isPresented: $showRecipeSheet) {
            RecipeSheetView(camera: camera)
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheetView(camera: camera)
        }
    }

    // MARK: - 主相机取景与清透浅湖蓝液态玻璃控制台

    private var cameraInterfaceView: some View {
        ZStack {
            // 1. 底层硬件预览层（单击仅对焦 · 双击精准死锁 AI 指引点 · 长按 AE/AF 锁 · 侧边快门）
            CameraPreviewView(
                session: camera.session,
                cameraPosition: camera.cameraPosition,
                overlayStore: camera.overlayStore,
                preferredOrientation: orientationController.activeInterfaceOrientation,
                onTapToFocus: { viewPoint, devicePoint in
                    ThermalPerformanceGovernor.shared.wakeUp()
                    camera.focusOnly(at: devicePoint)
                    triggerFocusIndicator(at: viewPoint, keepPersistent: false)
                },
                onDoubleTapToLockAI: { viewPoint, devicePoint, normalizedPortrait in
                    camera.lockAITarget(at: devicePoint, normalizedPortraitPoint: normalizedPortrait)
                    triggerFocusIndicator(at: viewPoint, keepPersistent: false)
                },
                onLongPressAEAFLock: { viewPoint, devicePoint in
                    camera.lockAEAF(at: devicePoint)
                    triggerFocusIndicator(at: viewPoint, keepPersistent: true)
                },
                onHardwareShutter: {
                    camera.requestCapturePhoto()
                }
            )
            .masterTonePreview(
                lutID: camera.resolvedEffectiveLook().lutID,
                preset: camera.resolvedEffectiveLook().fallbackPreset,
                optics: camera.filmOptics,
                isEnabled: camera.resolvedEffectiveLook().isColorActive && !camera.shouldUseMetalLUTOverlay
            )
            .ignoresSafeArea()
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        let newZoom = pinchStartZoom * value
                        camera.setZoom(displayFactor: newZoom, ramp: false)
                    }
                    .onEnded { _ in
                        pinchStartZoom = camera.displayZoomFactor
                    }
            )
            .onChange(of: camera.displayZoomFactor) { newVal in
                pinchStartZoom = newVal
            }

            // 1a. 60fps Metal GPU 真 3D LUT 所见即所得叠加层（触控完全穿透给底层）
            if settings.isMetalLUTPreviewEnabled && camera.shouldUseMetalLUTOverlay && camera.isFirstFrameReady {
                MetalLUTPreviewView(renderer: camera.metalRenderer)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 1b. 手持慢门实时流光渐进预览层
            if let slowPreview = camera.longExposurePreviewImage {
                Image(uiImage: slowPreview)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            // 1c. PRO 模式实时对焦峰值与过曝斑马纹叠加层
            if let assistImage = camera.proAssistOverlayImage,
               (camera.isFocusPeakingEnabled || camera.isZebraEnabled) {
                Image(uiImage: assistImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 2. 独立 120Hz 像素级校准动态引导层（已取消黄金分割线等静态构图线，仅保留水平仪与 AI 追踪/引导点）
            CompositionOverlayView(
                store: camera.overlayStore,
                aspectRatioMode: camera.aspectRatioMode,
                isAIEnabled: camera.isAIEnabled,
                focusIndicatorPoint: nil
            )
            .ignoresSafeArea()

            // 2b. 专业交互式对焦框 + 右侧垂直滑动 EV 曝光太阳滑杆 + 长按 AE/AF 锁定标识
            if let fp = focusPoint {
                interactiveFocusExposureReticle(at: fp)
                    .ignoresSafeArea()
            }

            // 3. 倒计时自拍 / AI 连拍实时进度提示（系统级原生旋转，零双重旋转）
            if camera.timerCountdownRemaining > 0 {
                Text("\(camera.timerCountdownRemaining)")
                    .font(.system(size: 118, weight: .ultraLight, design: .rounded))
                    .foregroundStyle(GSTheme.lakeGradient)
                    .shadow(color: GSTheme.lakePrimary.opacity(0.55), radius: 22)
                    .allowsHitTesting(false)
            } else if let hdrText = camera.smartHDRProgressText {
                HStack(spacing: 6) {
                    Image(systemName: "sun.max.trianglebadge.exclamationmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text(hdrText)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.58, shadowRadius: 14)
                .allowsHitTesting(false)
            } else if let burstText = camera.burstProgressText {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.forward.dottedline")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text("AI BURST · \(burstText)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.56, shadowRadius: 14)
                .allowsHitTesting(false)
            } else if camera.longExposureProgress > 0.01 {
                HStack(spacing: 7) {
                    Circle()
                        .fill(GSTheme.lakeMist)
                        .frame(width: 6.5, height: 6.5)
                    Text("\(camera.longExposureStyle.localizedName) · \(Int(camera.longExposureProgress * 100))%")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.58, shadowRadius: 14)
                .allowsHitTesting(false)
            }

            // 4. 拍照瞬间快门微暗闪效果
            if showShutterFlash {
                Color.black
                    .opacity(0.58)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 5. 横竖屏自适应液态玻璃控制台（竖屏经典上下排布 / 横屏专业电影监视器左右分栏，全向适配灵动岛安全区）
            GeometryReader { layoutGeo in
                let isLandscape = layoutGeo.size.width > layoutGeo.size.height
                if isLandscape {
                    landscapeCinemaMonitorHUD(safeArea: layoutGeo.safeAreaInsets)
                } else {
                    portraitStandardHUD
                }
            }
        }
    }

    // MARK: - 竖屏标准控制台

    private var portraitStandardHUD: some View {
        VStack(spacing: 8) {
            GuidanceHUDView(
                camera: camera,
                onOpenMasterLibrary: { showMasterLibrary = true },
                onOpenRecipes: { showRecipeSheet = true },
                onOpenSettings: {
                    showSettingsSheet = true
                    AcousticHapticEngine.shared.playDialTick()
                }
            )
            .padding(.top, 8)

            // 可选实时 32 通道液态玻璃亮度直方图（右上悬浮）
            if camera.isHistogramVisible {
                HStack {
                    Spacer()
                    LiveHistogramView(store: camera.overlayStore)
                        .padding(.trailing, 16)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .topTrailing)))
            }

            Spacer()

            // 轻盈液态玻璃 Toast 提示
            if let toast = camera.saveToastMessage {
                HStack(spacing: 6) {
                    Circle()
                        .fill(GSTheme.lakeMist)
                        .frame(width: 5, height: 5)
                    Text(toast)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.95))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7.5)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.56, shadowRadius: 12)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // PRO 专业液态玻璃抽屉（手动 M 档 / 48 套 3D LUT 与胶片光学 / 专业辅助）
            if camera.isProDrawerOpen && !settings.isZenViewfinderMode {
                ProControlsDrawerView(
                    camera: camera,
                    onOpenSettings: {
                        showSettingsSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 专属模式情境微调胶囊（仅在非纯净模式下按需浮出）
            if !camera.isProDrawerOpen && !settings.isZenViewfinderMode {
                modeContextualBar
            }

            // 竖屏选用 65:24 / 2.39:1 超宽电影画幅时悬浮「一键横屏」优雅微胶囊（不强行抢转）
            if !settings.isZenViewfinderMode && !camera.isProDrawerOpen &&
                (camera.aspectRatioMode == .xpan65x24 || camera.aspectRatioMode == .cinema239) {
                Button {
                    orientationController.forceEnterLandscape()
                    AcousticHapticEngine.shared.playFocusLock()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.landscape.rotate")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(GSTheme.lakeMist)
                        Text(loc.t("点此一键横屏 · 展开全宽电影画幅", en: "Tap for Full-Width Landscape", ja: "タップで横向きシネマ展開"))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.94))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6.5)
                    .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.50, shadowRadius: 10)
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            // 机械表冠触觉精密滚轮（EV / ZOOM / LUT 三模极速直调）
            if showPrecisionDial && !camera.isProDrawerOpen && !settings.isZenViewfinderMode {
                PrecisionDialWheel(camera: camera, activeParam: $precisionDialParam, compact: false)
                    .padding(.horizontal, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 清透浅湖蓝液态玻璃变焦轮盘 + 精密滚轮开关
            if !settings.isZenViewfinderMode && camera.maxDisplayZoomFactor > camera.minDisplayZoomFactor + 0.05 {
                HStack(spacing: 8) {
                    ZoomWheelView(
                        currentZoom: camera.displayZoomFactor,
                        minZoom: camera.minDisplayZoomFactor,
                        maxZoom: camera.maxDisplayZoomFactor,
                        presets: camera.availableZoomPresets,
                        onSelectPreset: { preset in
                            camera.setZoom(displayFactor: preset, ramp: true)
                            pinchStartZoom = preset
                            AcousticHapticEngine.shared.playDialTick()
                        },
                        onDragZoom: { zoom in
                            camera.setZoom(displayFactor: zoom, ramp: false)
                            pinchStartZoom = zoom
                        }
                    )

                    Button {
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            showPrecisionDial.toggle()
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "dial.medium.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(showPrecisionDial ? GSTheme.deepInk : GSTheme.lakeMist)
                            .frame(width: 34, height: 34)
                            .background(
                                showPrecisionDial ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.clear),
                                in: Circle()
                            )
                            .gsLiquidGlassCircle(highlighted: showPrecisionDial, tintOpacity: 0.44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 1)
            }

            // 底部：四大模式切换条 + 大师流 + 严格对称快门控制台
            bottomControlPanel
        }
    }

    // MARK: - 横屏专业电影监视器控制台（左工具栏 · 中央超宽视野与 AI 导演 · 右手拇指快门区）

    private func landscapeCinemaMonitorHUD(safeArea: EdgeInsets) -> some View {
        let leadingClearance = max(12, safeArea.leading + 4)
        let trailingClearance = max(14, safeArea.trailing + 4)

        return HStack(spacing: 0) {
            // 1. 左侧液态玻璃专业工具竖栏（设置 / 闪光 / 画幅 / 方向锁 / 纯净 / PRO / AI）
            VStack(spacing: 8) {
                Button {
                    showSettingsSheet = true
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.88))
                        .frame(width: 38, height: 30)
                }

                Button {
                    camera.cycleFlashMode()
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    let sym: String = (camera.flashMode == .on) ? "bolt.fill" : (camera.flashMode == .auto ? "bolt.badge.a.fill" : "bolt.slash")
                    Image(systemName: sym)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(camera.flashMode == .on ? GSTheme.lakeMist : .white.opacity(0.86))
                        .frame(width: 38, height: 30)
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        camera.aspectRatioMode = camera.aspectRatioMode.next
                    }
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Text(camera.aspectRatioMode.rawValue)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(camera.aspectRatioMode == .full ? .white.opacity(0.90) : GSTheme.lakeMist)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6)
                        .frame(height: 26)
                        .background(Color.white.opacity(camera.aspectRatioMode == .full ? 0.08 : 0.16), in: Capsule())
                }

                // 一键方向锁定 / 双击返回竖屏
                Button {
                    orientationController.toggleOrientationLock()
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Image(systemName: orientationController.isOrientationLocked ? "lock.rotation" : "rectangle.landscape.rotate")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(orientationController.isOrientationLocked ? GSTheme.lakeMist : .white.opacity(0.84))
                        .frame(width: 38, height: 28)
                }

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        settings.isZenViewfinderMode.toggle()
                        if settings.isZenViewfinderMode { camera.isProDrawerOpen = false }
                    }
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Image(systemName: settings.isZenViewfinderMode ? "eye.slash.fill" : "viewfinder")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(settings.isZenViewfinderMode ? GSTheme.lakeMist : .white.opacity(0.84))
                        .frame(width: 38, height: 28)
                }

                Divider()
                    .background(Color.white.opacity(0.18))
                    .frame(width: 24)

                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                        camera.isProDrawerOpen.toggle()
                    }
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Text("PRO")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(camera.isProDrawerOpen ? GSTheme.deepInk : GSTheme.lakeMist)
                        .frame(width: 40, height: 24)
                        .background(camera.isProDrawerOpen ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)), in: Capsule())
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        camera.isAIEnabled.toggle()
                    }
                    AcousticHapticEngine.shared.playDialTick()
                } label: {
                    Text("AI")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(camera.isAIEnabled ? GSTheme.deepInk : .white.opacity(0.60))
                        .frame(width: 40, height: 24)
                        .background(camera.isAIEnabled ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)), in: Capsule())
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .gsLiquidGlassCard(cornerRadius: 22, highlighted: camera.isProDrawerOpen, tintOpacity: 0.44, shadowRadius: 10)
            .padding(.leading, leadingClearance)

            // 2. 中央超宽视野（顶部：风格模板 + AI 导演胶囊；底部：焦段条 / 胶片快捷条 / PRO 抽屉）
            VStack(spacing: 6) {
                if !settings.isZenViewfinderMode {
                    HStack(spacing: 8) {
                        Button {
                            showMasterLibrary = true
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: camera.masterSelection.manualMaster?.domain.symbolName ?? "sparkles")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(GSTheme.lakeMist)
                                Text(camera.masterSelection.manualMaster?.localizedName ?? loc.t("风格模板", en: "Styles", ja: "スタイル"))
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.95))
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(GSTheme.lakeMist.opacity(0.85))
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                        }
                        .gsLiquidGlassCapsule(highlighted: camera.masterSelection.manualMaster != nil)

                        if camera.isAIEnabled {
                            let fb = camera.feedback
                            let accent = fb.isOptimal ? GSTheme.lakeMist : GSTheme.lakePrimary
                            HStack(spacing: 7) {
                                Text(fb.activeMaster.localizedName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(accent)
                                Text("·")
                                    .foregroundColor(.white.opacity(0.35))
                                Text(fb.primaryHint)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.94))
                                    .lineLimit(1)
                                Text("\(fb.score)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(accent.opacity(0.18), in: Capsule())
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .gsLiquidGlassCapsule(highlighted: fb.isOptimal, tintOpacity: 0.44)
                        }
                    }
                    .padding(.top, 10)
                }

                Spacer()

                if let toast = camera.saveToastMessage {
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.95))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.56)
                }

                if showPrecisionDial && !camera.isProDrawerOpen && !settings.isZenViewfinderMode {
                    PrecisionDialWheel(camera: camera, activeParam: $precisionDialParam, compact: true)
                        .frame(maxWidth: 360)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if camera.isProDrawerOpen && !settings.isZenViewfinderMode {
                    ProControlsDrawerView(
                        camera: camera,
                        onOpenSettings: {
                            showSettingsSheet = true
                            AcousticHapticEngine.shared.playDialTick()
                        }
                    )
                    .frame(maxWidth: 480)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if !settings.isZenViewfinderMode {
                    HStack(spacing: 8) {
                        // 横屏焦段快捷切换
                        if camera.maxDisplayZoomFactor > camera.minDisplayZoomFactor + 0.05 {
                            HStack(spacing: 4) {
                                ForEach(camera.availableZoomPresets, id: \.self) { preset in
                                    let isSel = abs(camera.displayZoomFactor - preset) < 0.15
                                    Button {
                                        camera.setZoom(displayFactor: preset, ramp: true)
                                        pinchStartZoom = preset
                                        AcousticHapticEngine.shared.playDialTick()
                                    } label: {
                                        let label = preset < 1.0 ? String(format: "%.1f", preset) : "\(Int(preset.rounded()))x"
                                        Text(label)
                                            .font(.system(size: 10.5, weight: isSel ? .bold : .medium, design: .monospaced))
                                            .foregroundColor(isSel ? GSTheme.deepInk : .white.opacity(0.84))
                                            .padding(.horizontal, 7.5)
                                            .frame(height: 24)
                                            .background(isSel ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.clear), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .gsLiquidGlassCapsule(tintOpacity: 0.42)
                        }

                        // 精密触觉滚轮快捷开关
                        Button {
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                                showPrecisionDial.toggle()
                            }
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Image(systemName: "dial.medium.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(showPrecisionDial ? GSTheme.deepInk : GSTheme.lakeMist)
                                .frame(width: 28, height: 28)
                                .background(
                                    showPrecisionDial ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.clear),
                                    in: Circle()
                                )
                                .gsLiquidGlassCircle(highlighted: showPrecisionDial, tintOpacity: 0.44)
                        }
                        .buttonStyle(.plain)

                        // 横屏五大拍摄模式快捷条
                        HStack(spacing: 10) {
                            ForEach(ShootingMode.allCases) { mode in
                                let isSel = camera.shootingMode == mode
                                Button {
                                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                        camera.shootingMode = mode
                                    }
                                    AcousticHapticEngine.shared.playDialTick()
                                } label: {
                                    Text(mode.localizedTitle)
                                        .font(.system(size: 11, weight: isSel ? .bold : .medium))
                                        .foregroundColor(isSel ? GSTheme.lakeMist : .white.opacity(0.64))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .gsLiquidGlassCapsule(tintOpacity: 0.42)
                    }
                    .padding(.bottom, max(8, safeArea.bottom))
                }
            }
            .frame(maxWidth: .infinity)

            // 3. 右侧拇指快门竖栏（前后摄翻转 + 配方 + 大号液态快门 + 胶卷/AI暗房）
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Button {
                        showRecipeSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "camera.filters")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(camera.selectedLUTID != nil ? GSTheme.lakeMist : .white.opacity(0.84))
                            .frame(width: 36, height: 36)
                            .gsLiquidGlassCircle(highlighted: camera.selectedLUTID != nil, tintOpacity: 0.46)
                    }

                    Button {
                        camera.switchCamera()
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.94))
                            .frame(width: 36, height: 36)
                            .gsLiquidGlassCircle(tintOpacity: 0.46)
                    }
                }

                LiquidShutterContainer(
                    store: camera.overlayStore,
                    isOptimal: camera.isAIEnabled && camera.feedback.isOptimal,
                    isCapturing: camera.isCapturing,
                    countdownRemaining: camera.timerCountdownRemaining,
                    longExposureProgress: camera.longExposureProgress
                ) {
                    camera.requestCapturePhoto()
                }

                HStack(spacing: 8) {
                    Button {
                        showFilmRollSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Group {
                            if let img = camera.lastCapturedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                Image(systemName: "film.stack")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(GSTheme.lakeMist)
                            }
                        }
                        .frame(width: 40, height: 40)
                        .gsLiquidGlassCard(cornerRadius: 11, highlighted: camera.lastCapturedImage != nil, tintOpacity: 0.46, shadowRadius: 6)
                    }

                    Button {
                        darkroomInitialImage = camera.lastCapturedImage
                        showDarkroomSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(GSTheme.lakeMist)
                            .frame(width: 36, height: 36)
                            .gsLiquidGlassCircle(tintOpacity: 0.44)
                    }
                }
            }
            .padding(.trailing, trailingClearance)
            .padding(.leading, 8)
            .frame(maxHeight: .infinity)
            .background(
                LinearGradient(
                    colors: [Color.clear, GSTheme.obsidianCanvas.opacity(0.72)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .ignoresSafeArea(edges: .trailing)
            )
        }
    }

    // MARK: - 交互式对焦框 + 垂直拖动 EV 曝光太阳滑杆 + AE/AF 锁定

    private func interactiveFocusExposureReticle(at point: CGPoint) -> some View {
        let evNorm = CGFloat((camera.exposureBias + 2.0) / 4.0) // 0.0 ~ 1.0
        let trackH: CGFloat = 86
        let sunYOffset = (0.5 - evNorm) * trackH
        let accent = camera.isAEAFLocked ? GSTheme.lakeMist : GSTheme.lakePrimary

        return HStack(spacing: 12) {
            VStack(spacing: 4) {
                if camera.isAEAFLocked {
                    Text("AE/AF LOCK")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(GSTheme.deepInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(GSTheme.lakeGradient)
                        .clipShape(Capsule())
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(accent, lineWidth: camera.isAEAFLocked ? 1.8 : 1.35)
                        .frame(width: 66, height: 66)
                        .shadow(color: accent.opacity(0.65), radius: 6)

                    Circle()
                        .fill(accent)
                        .frame(width: 4.5, height: 4.5)
                }
            }

            // 垂直 EV 曝光太阳拖动条（手指上下滑直调 -2.0 ~ +2.0 EV）
            ZStack {
                Capsule()
                    .fill(Color.white.opacity(0.24))
                    .frame(width: 2.2, height: trackH)

                VStack(spacing: 2) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GSTheme.lakeGradient)
                        .shadow(color: GSTheme.lakeMist.opacity(0.8), radius: 5)
                    if isDraggingFocusEV || abs(camera.exposureBias) > 0.05 {
                        Text(String(format: "%+.1f", camera.exposureBias))
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                    }
                }
                .offset(y: sunYOffset)
            }
            .frame(width: 44, height: trackH + 34)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        if !isDraggingFocusEV {
                            isDraggingFocusEV = true
                            dragStartEV = camera.exposureBias
                            focusHideWorkItem?.cancel()
                        }
                        let deltaEV = Float(-value.translation.height / 78.0) * 2.0
                        let nextEV = max(-2.0, min(2.0, dragStartEV + deltaEV))
                        let quantized = (nextEV * 10.0).rounded() / 10.0
                        if abs(quantized - camera.exposureBias) >= 0.1 {
                            camera.setExposureBias(quantized)
                            AcousticHapticEngine.shared.playDialTick()
                        }
                    }
                    .onEnded { _ in
                        isDraggingFocusEV = false
                        if !camera.isAEAFLocked {
                            scheduleFocusAutoHide(delay: 2.2)
                        }
                    }
            )
        }
        .position(x: min(max(point.x + 22, 68), UIScreen.main.bounds.width - 72),
                  y: min(max(point.y, 130), UIScreen.main.bounds.height - 230))
        .transition(.scale(scale: 1.12).combined(with: .opacity))
    }

    // MARK: - 专属拍摄模式情境微调胶囊（大光圈 / 慢门 / AI 连拍）

    @ViewBuilder
    private var modeContextualBar: some View {
        switch camera.shootingMode {
        case .photo:
            EmptyView()

        case .smartHDR:
            HStack(spacing: 8) {
                Image(systemName: "sun.max.trianglebadge.exclamationmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(GSTheme.lakeMist)
                Text(loc.t("三帧包围曝光融合 (-1.5 / 0 / +1.5 EV)", en: "3-Frame HDR Bracket (-1.5 / 0 / +1.5 EV)", ja: "3枚 HDR ブラケット (-1.5/0/+1.5 EV)"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.90))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5.5)
            .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.48, shadowRadius: 10)
            .transition(.opacity.combined(with: .move(edge: .bottom)))

        case .aperture:
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text(camera.aperturePreset.lensSignature)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.76))
                }
                .padding(.leading, 10)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(AperturePreset.allCases) { ap in
                            let sel = camera.aperturePreset == ap
                            Button {
                                camera.aperturePreset = ap
                                AcousticHapticEngine.shared.playDialTick()
                            } label: {
                                Text(ap.rawValue)
                                    .font(.system(size: 10.5, weight: sel ? .bold : .medium, design: .monospaced))
                                    .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.84))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4.5)
                                    .background(sel ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.trailing, 8)
                }
            }
            .padding(.vertical, 5)
            .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.46, shadowRadius: 10)
            .padding(.horizontal, 16)
            .transition(.opacity.combined(with: .move(edge: .bottom)))

        case .longExposure:
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(LongExposureStyle.allCases) { st in
                        let sel = camera.longExposureStyle == st
                        Button {
                            camera.longExposureStyle = st
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: st.symbolName)
                                    .font(.system(size: 9.5))
                                Text(st.localizedName)
                                    .font(.system(size: 10.5, weight: sel ? .bold : .medium))
                            }
                            .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.84))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(sel ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                            .clipShape(Capsule())
                        }
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 0.7, height: 14)

                    ForEach(LongExposureDuration.allCases) { dur in
                        let sel = camera.longExposureDuration == dur
                        Button {
                            camera.longExposureDuration = dur
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(dur.label)
                                .font(.system(size: 10, weight: sel ? .bold : .medium, design: .monospaced))
                                .foregroundColor(sel ? GSTheme.lakeMist : .white.opacity(0.72))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 4)
                                .background(sel ? GSTheme.lakePrimary.opacity(0.22) : Color.clear)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.48, shadowRadius: 10)
            }
            .padding(.horizontal, 12)
            .transition(.opacity.combined(with: .move(edge: .bottom)))

        case .burst:
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(GSTheme.lakeMist)
                Text(loc.t("AI 清晰度 + 睁眼 + 构图优选", en: "AI Sharpness · Eyes · Score", ja: "AI ベストショット選出"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.84))

                ForEach(BurstShotCount.allCases) { c in
                    let sel = camera.burstCount == c
                    Button {
                        camera.burstCount = c
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Text(c.label)
                            .font(.system(size: 10, weight: sel ? .bold : .medium))
                            .foregroundColor(sel ? GSTheme.deepInk : .white.opacity(0.82))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(sel ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5.5)
            .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.46, shadowRadius: 10)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    // MARK: - 底部控制栏（纯净胶片 LUT 快捷条 + 极简水平模式条 + 严格对称快门控制台）

    private var orderedQuickLUTs: [FilmLUTPreset] {
        let favs = settings.favoriteLUTIDs
        let favoriteList = favs.compactMap { id in FilmLUTLibrary.allLUTs.first(where: { $0.id == id }) }
        let rest = FilmLUTLibrary.allLUTs.filter { !favs.contains($0.id) }
        return favoriteList + rest
    }

    private var bottomControlPanel: some View {
        VStack(spacing: 10) {
            // 0. 60fps 实时胶片强度内联微调条（再次轻点已选胶片即浮出，零弹窗干扰）
            if !settings.isZenViewfinderMode && showQuickLUTIntensitySlider && camera.selectedLUTID != nil && camera.isMasterToneEnabled {
                HStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Slider(value: $camera.filmOptics.lutIntensity, in: 0.0...1.0, step: 0.05)
                        .tint(GSTheme.lakePrimary)
                    Text("\(Int((camera.filmOptics.lutIntensity * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.92))
                        .frame(width: 36, alignment: .trailing)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showQuickLUTIntensitySlider = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white.opacity(0.62))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.52, shadowRadius: 10)
                .padding(.horizontal, 22)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // 1. 纯净电影胶片 LUT 快捷流（支持收藏置顶 + 长按收藏/取消 + 轻点已选胶片调强度）
            if !settings.isZenViewfinderMode {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        let isNatural = (camera.selectedLUTID == nil && !camera.isAutoFilmLookEnabled) || !camera.isMasterToneEnabled
                        let isAIAutoFilm = (camera.selectedLUTID == nil && camera.isAutoFilmLookEnabled && camera.isMasterToneEnabled)

                        // 原片自然
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                camera.selectedLUTID = nil
                                camera.isAutoFilmLookEnabled = false
                                showQuickLUTIntensitySlider = false
                            }
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            Text(loc.t("原片", en: "Natural", ja: "原色"))
                                .font(.system(size: 11, weight: isNatural ? .bold : .medium))
                                .foregroundColor(isNatural ? GSTheme.deepInk : .white.opacity(0.86))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5.5)
                                .background {
                                    if isNatural {
                                        Capsule().fill(GSTheme.lakeGradient)
                                    } else {
                                        Capsule().fill(GSTheme.smokedGlassBase.opacity(0.45))
                                    }
                                }
                                .overlay(
                                    Capsule().stroke(isNatural ? GSTheme.lakeMist.opacity(0.85) : Color.white.opacity(0.14), lineWidth: 0.75)
                                )
                                .clipShape(Capsule())
                        }

                        // 可选 AI 自动配片（由 102MB AestheticSceneNet 千类场景驱动）
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                camera.selectedLUTID = nil
                                camera.isAutoFilmLookEnabled = true
                                camera.isMasterToneEnabled = true
                                showQuickLUTIntensitySlider = false
                            }
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(loc.t("AI 配片", en: "AI Film", ja: "AI 配片"))
                                    .font(.system(size: 11, weight: isAIAutoFilm ? .bold : .medium))
                            }
                            .foregroundColor(isAIAutoFilm ? GSTheme.deepInk : .white.opacity(0.86))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5.5)
                            .background {
                                if isAIAutoFilm {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(GSTheme.smokedGlassBase.opacity(0.45))
                                }
                            }
                            .overlay(
                                Capsule().stroke(isAIAutoFilm ? GSTheme.lakeMist.opacity(0.85) : Color.white.opacity(0.14), lineWidth: 0.75)
                            )
                            .clipShape(Capsule())
                        }

                        // 48 款 3D 电影胶片 LUT（收藏自动置顶，长按收藏/取消，再次点击已选款展开强度条）
                        ForEach(orderedQuickLUTs) { lut in
                            let isSelected = (camera.selectedLUTID == lut.id && camera.isMasterToneEnabled)
                            let isAIRecommended = isAIAutoFilm && (camera.resolvedEffectiveLook().lutID == lut.id)
                            let isFav = settings.isFavoriteLUT(lut.id)
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    if isSelected {
                                        showQuickLUTIntensitySlider.toggle()
                                    } else {
                                        camera.selectedLUTID = lut.id
                                        camera.isAutoFilmLookEnabled = false
                                        camera.isMasterToneEnabled = true
                                    }
                                }
                                AcousticHapticEngine.shared.playDialTick()
                            } label: {
                                HStack(spacing: 5) {
                                    if isFav {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 7.5))
                                            .foregroundColor(isSelected ? GSTheme.deepInk : GSTheme.lakeMist)
                                    } else {
                                        Circle()
                                            .fill(Color(red: lut.swatchR, green: lut.swatchG, blue: lut.swatchB))
                                            .frame(width: 7, height: 7)
                                            .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 0.5))
                                    }
                                    Text(lut.localizedName)
                                        .font(.system(size: 11, weight: (isSelected || isAIRecommended) ? .semibold : .regular))
                                    if isSelected {
                                        Text("\(Int((camera.filmOptics.lutIntensity * 100).rounded()))%")
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .opacity(0.76)
                                    }
                                }
                                .foregroundColor(isSelected ? GSTheme.deepInk : (isAIRecommended ? GSTheme.lakeMist : .white.opacity(0.84)))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5.5)
                                .background {
                                    if isSelected {
                                        Capsule().fill(GSTheme.lakeGradient)
                                    } else {
                                        Capsule().fill(
                                            isAIRecommended
                                                ? GSTheme.lakePrimary.opacity(0.18)
                                                : GSTheme.smokedGlassBase.opacity(0.42)
                                        )
                                    }
                                }
                                .overlay(
                                    Capsule().stroke(
                                        isSelected
                                            ? GSTheme.lakeMist.opacity(0.85)
                                            : (isAIRecommended ? GSTheme.lakeMist.opacity(0.55) : Color.white.opacity(0.12)),
                                        lineWidth: 0.75
                                    )
                                )
                                .clipShape(Capsule())
                            }
                            .simultaneousGesture(
                                LongPressGesture(minimumDuration: 0.45)
                                    .onEnded { _ in
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                            settings.toggleFavoriteLUT(lut.id)
                                        }
                                        AcousticHapticEngine.shared.playOptimalCue()
                                    }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // 2. 快门上方极简水平五大拍摄模式条（照片 · 智能 HDR · 大光圈 · 慢门 · AI 连拍）
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 18) {
                        ForEach(ShootingMode.allCases) { mode in
                            let isSelected = camera.shootingMode == mode
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    camera.shootingMode = mode
                                }
                                AcousticHapticEngine.shared.playDialTick()
                            } label: {
                                VStack(spacing: 4) {
                                    Text(mode.localizedTitle)
                                        .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                                        .tracking(0.5)
                                        .foregroundColor(isSelected ? GSTheme.lakeMist : .white.opacity(0.58))
                                        .shadow(color: isSelected ? GSTheme.lakePrimary.opacity(0.65) : .clear, radius: 6)

                                    Circle()
                                        .fill(isSelected ? GSTheme.lakeMist : Color.clear)
                                        .frame(width: 4, height: 4)
                                        .shadow(color: GSTheme.lakeMist.opacity(0.85), radius: 3)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                    .frame(minWidth: UIScreen.main.bounds.width)
                }
                .padding(.top, 2)
            }

            // 3. 严格对称三件套（竖屏零旋转）：左（胶卷相册 + AI 暗房） · 中（液态快门） · 右（配方 + 翻转镜头）
            HStack(alignment: .center) {
                // 左侧 96pt 固定宽度容器，保证快门绝对视觉居中
                HStack(spacing: 10) {
                    Button {
                        showFilmRollSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        ZStack {
                            Group {
                                if let img = camera.lastCapturedImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    VStack(spacing: 2) {
                                        Image(systemName: "film.stack")
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundColor(GSTheme.lakeMist)
                                        Text(loc.t("胶卷", en: "Roll", ja: "ロール"))
                                            .font(.system(size: 8.5, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.82))
                                    }
                                }
                            }
                            .frame(width: 48, height: 48)
                            .gsLiquidGlassCard(cornerRadius: 13, highlighted: camera.lastCapturedImage != nil || camera.pendingRenderCount > 0, tintOpacity: 0.45, shadowRadius: 8)

                            // 非阻塞后台渲染队列指示环（随按随拍零卡顿，直观显示后台出片状态）
                            if camera.pendingRenderCount > 0 {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.black.opacity(0.42))
                                    .frame(width: 48, height: 48)
                                ProgressView()
                                    .tint(GSTheme.lakeMist)
                                    .scaleEffect(0.75)
                                if camera.pendingRenderCount > 1 {
                                    Text("\(camera.pendingRenderCount)")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(GSTheme.deepInk)
                                        .padding(.horizontal, 4.5)
                                        .padding(.vertical, 1)
                                        .background(GSTheme.lakeGradient, in: Capsule())
                                        .offset(x: 16, y: -16)
                                }
                            }
                        }
                    }

                    Button {
                        darkroomInitialImage = camera.lastCapturedImage
                        showDarkroomSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(GSTheme.lakeMist)
                            .frame(width: 36, height: 36)
                            .gsLiquidGlassCircle(tintOpacity: 0.44)
                    }
                }
                .frame(width: 96, alignment: .leading)

                Spacer()

                // 中央：独立订阅自动快门与慢门进度的液态玻璃浅湖蓝快门
                LiquidShutterContainer(
                    store: camera.overlayStore,
                    isOptimal: camera.isAIEnabled && camera.feedback.isOptimal,
                    isCapturing: camera.isCapturing,
                    countdownRemaining: camera.timerCountdownRemaining,
                    longExposureProgress: camera.longExposureProgress
                ) {
                    camera.requestCapturePhoto()
                }

                Spacer()

                // 右侧 96pt 镜像宽度容器：配方 Recipe + 前后摄翻转
                HStack(spacing: 10) {
                    Button {
                        showRecipeSheet = true
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "camera.filters")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(camera.isMasterToneEnabled ? GSTheme.lakeMist : .white.opacity(0.75))
                            .frame(width: 38, height: 38)
                            .gsLiquidGlassCircle(highlighted: camera.selectedLUTID != nil, tintOpacity: 0.44)
                    }

                    Button {
                        camera.switchCamera()
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(.white.opacity(0.94))
                            .frame(width: 46, height: 46)
                            .gsLiquidGlassCircle(tintOpacity: 0.46)
                    }
                }
                .frame(width: 96, alignment: .trailing)
            }
            .padding(.horizontal, 22)
        }
        .padding(.top, 8)
        .padding(.bottom, 20)
        .background(
            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0.0),
                    .init(color: GSTheme.smokedGlassBase.opacity(0.32), location: 0.36),
                    .init(color: GSTheme.obsidianCanvas.opacity(0.74), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 无相机权限引导页（液态玻璃浅湖蓝）

    private var permissionDeniedView: some View {
        ZStack {
            GSTheme.sheetBackdrop
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(GSTheme.lakePrimary.opacity(0.14))
                        .frame(width: 84, height: 84)
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(GSTheme.lakeGradient)
                }
                .gsLiquidGlassCircle(highlighted: true, tintOpacity: 0.5)

                Text(loc.t("需要相机访问权限", en: "Camera Access Required", ja: "カメラへのアクセスが必要です"))
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)

                Text(loc.t("请在「设置 → GS 观帧」中允许访问相机，以开启实时 AI 构图取景功能。", en: "Please enable Camera access in Settings for GS Frame.", ja: "設定からカメラアクセスを許可してください。"))
                    .font(.system(size: 13.5))
                    .foregroundColor(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Button(loc.t("前往系统设置", en: "Open Settings", ja: "設定を開く")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(GSTheme.deepInk)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(GSTheme.lakeGradient)
                .clipShape(Capsule())
                .shadow(color: GSTheme.lakePrimary.opacity(0.4), radius: 10)
            }
            .padding(28)
            .gsLiquidGlassCard(cornerRadius: 26, highlighted: true, tintOpacity: 0.58)
            .padding(.horizontal, 28)
        }
    }

    // MARK: - 交互辅助

    private func triggerFlashEffect() {
        withAnimation(.easeOut(duration: 0.08)) {
            showShutterFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            withAnimation(.easeIn(duration: 0.14)) {
                showShutterFlash = false
            }
        }
    }

    private func triggerFocusIndicator(at point: CGPoint, keepPersistent: Bool) {
        focusHideWorkItem?.cancel()
        withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
            focusPoint = point
        }
        if !keepPersistent {
            scheduleFocusAutoHide(delay: 3.0)
        }
    }

    private func scheduleFocusAutoHide(delay: Double) {
        focusHideWorkItem?.cancel()
        let item = DispatchWorkItem {
            if !isDraggingFocusEV && !camera.isAEAFLocked {
                withAnimation(.easeOut(duration: 0.25)) {
                    focusPoint = nil
                }
            }
        }
        focusHideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }
}

/// 独立订阅 TrackingOverlayStore 的快门容器：使 0.6s 自动快门与慢门充能光弧以 60fps 丝滑绘制，且不触发 ContentView 主树重建
private struct LiquidShutterContainer: View {
    @ObservedObject var store: TrackingOverlayStore
    let isOptimal: Bool
    let isCapturing: Bool
    let countdownRemaining: Int
    let longExposureProgress: Double
    let action: () -> Void

    var body: some View {
        GSLiquidShutterButton(
            isOptimal: isOptimal,
            isCapturing: isCapturing,
            countdownRemaining: countdownRemaining,
            autoShutterProgress: max(store.autoShutterProgress, longExposureProgress),
            action: action
        )
    }
}
