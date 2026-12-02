import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraManager()
    @ObservedObject private var loc = LocalizationManager.shared

    @State private var focusPoint: CGPoint?
    @State private var showShutterFlash = false
    @State private var showPreviewSheet = false
    @State private var showDarkroomSheet = false
    @State private var showMasterLibrary = false
    @State private var showRecipeSheet = false
    @State private var pinchStartZoom: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.authorizationDenied {
                permissionDeniedView
            } else {
                cameraInterfaceView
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
        .sheet(isPresented: $showPreviewSheet) {
            if let img = camera.lastCapturedImage {
                PhotoPreviewSheet(
                    image: img,
                    metadata: camera.lastCapturedMetadata,
                    onOpenDarkroom: {
                        showDarkroomSheet = true
                    }
                )
            }
        }
        .sheet(isPresented: $showDarkroomSheet) {
            AIDarkroomView(initialImage: camera.lastCapturedImage)
        }
        .sheet(isPresented: $showMasterLibrary) {
            MasterLibrarySheet(camera: camera)
        }
        .sheet(isPresented: $showRecipeSheet) {
            RecipeSheetView(camera: camera)
        }
    }

    // MARK: - 主相机取景与清透浅湖蓝液态玻璃控制台

    private var cameraInterfaceView: some View {
        ZStack {
            // 1. 全屏实时相机取景层（60fps 硬件加速预览 + 轻点对焦锁物 + iPhone 16 侧边快门）
            CameraPreviewView(
                session: camera.session,
                cameraPosition: camera.cameraPosition,
                overlayStore: camera.overlayStore,
                onTapToFocusAndLock: { viewPoint, devicePoint, normalizedPortrait in
                    camera.focusAndLock(at: devicePoint, normalizedPortraitPoint: normalizedPortrait)
                    triggerFocusIndicator(at: viewPoint)
                },
                onHardwareShutter: {
                    camera.requestCapturePhoto()
                }
            )
            .masterTonePreview(
                lutID: camera.selectedLUTID,
                preset: camera.feedback.activeMaster.tonePreset,
                optics: camera.filmOptics,
                isEnabled: camera.isMasterToneEnabled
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

            // 1b. PRO 模式实时对焦峰值与过曝斑马纹叠加层
            if let assistImage = camera.proAssistOverlayImage,
               (camera.isFocusPeakingEnabled || camera.isZebraEnabled) {
                Image(uiImage: assistImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 2. 独立 60fps 像素级校准构图引导层（订阅 TrackingOverlayStore，不触发本页重建）
            CompositionOverlayView(
                store: camera.overlayStore,
                aspectRatioMode: camera.aspectRatioMode,
                isGridVisible: camera.isGridVisible,
                isAIEnabled: camera.isAIEnabled,
                focusIndicatorPoint: focusPoint
            )
            .ignoresSafeArea()

            // 3. 倒计时自拍超大清透浅湖蓝数字
            if camera.timerCountdownRemaining > 0 {
                Text("\(camera.timerCountdownRemaining)")
                    .font(.system(size: 118, weight: .ultraLight, design: .rounded))
                    .foregroundStyle(GSTheme.lakeGradient)
                    .shadow(color: GSTheme.lakePrimary.opacity(0.55), radius: 22)
                    .allowsHitTesting(false)
            }

            // 4. 拍照瞬间快门微暗闪效果
            if showShutterFlash {
                Color.black
                    .opacity(0.58)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 5. 上下液态玻璃浮岛与 PRO 抽屉
            VStack(spacing: 8) {
                GuidanceHUDView(
                    camera: camera,
                    onOpenMasterLibrary: { showMasterLibrary = true },
                    onOpenRecipes: { showRecipeSheet = true }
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

                // PRO 专业液态玻璃抽屉（手动 M 档 / 32 套 3D LUT 与胶片光学 / 专业辅助）
                if camera.isProDrawerOpen {
                    ProControlsDrawerView(camera: camera)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // 清透浅湖蓝液态玻璃变焦轮盘
                if camera.maxDisplayZoomFactor > camera.minDisplayZoomFactor + 0.05 {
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
                    .padding(.bottom, 2)
                }

                // 底部无冗余大师流 + 严格对称快门控制台
                bottomControlPanel
            }
        }
    }

    // MARK: - 底部控制栏（零重复入口、严格左右对称）

    private var orderedQuickMasters: [MasterStyle] {
        let activeDomain = camera.feedback.activeMaster.domain
        let sameDomain = MasterPhotographyLibrary.allMasters.filter { $0.domain == activeDomain }
        let others = MasterPhotographyLibrary.allMasters.filter { $0.domain != activeDomain }
        return sameDomain + others
    }

    private var bottomControlPanel: some View {
        VStack(spacing: 14) {
            // 极简透明大师快捷流（已去除与顶栏重复的“大师库 / 配方”胶囊）
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    let isAuto = camera.masterSelection.isAuto
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            camera.selectMaster(nil)
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10, weight: .semibold))
                            Text(loc.t("AI 自动", en: "AI Auto", ja: "AI 自動"))
                                .font(.system(size: 11, weight: isAuto ? .bold : .medium))
                        }
                        .foregroundColor(isAuto ? GSTheme.deepInk : .white.opacity(0.86))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background {
                            if isAuto {
                                Capsule().fill(GSTheme.lakeGradient)
                            } else {
                                Capsule().fill(GSTheme.smokedGlassBase.opacity(0.45))
                            }
                        }
                        .overlay {
                            Capsule()
                                .stroke(
                                    isAuto ? GSTheme.lakeMist.opacity(0.8) : Color.white.opacity(0.14),
                                    lineWidth: 0.75
                                )
                        }
                        .clipShape(Capsule())
                    }

                    ForEach(orderedQuickMasters) { master in
                        let isSelected = camera.masterSelection.manualMaster?.id == master.id
                        let isAutoHighlighted = isAuto && camera.feedback.activeMaster.id == master.id
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                camera.selectMaster(master)
                            }
                            AcousticHapticEngine.shared.playDialTick()
                        } label: {
                            HStack(spacing: 4) {
                                Text(master.name)
                                    .font(.system(size: 11, weight: (isSelected || isAutoHighlighted) ? .semibold : .regular))
                                Text(master.domain.rawValue)
                                    .font(.system(size: 9, weight: .medium))
                                    .opacity(isSelected ? 0.78 : 0.56)
                            }
                            .foregroundColor(isSelected ? GSTheme.deepInk : (isAutoHighlighted ? GSTheme.lakeMist : .white.opacity(0.84)))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background {
                                if isSelected {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(
                                        isAutoHighlighted
                                            ? GSTheme.lakePrimary.opacity(0.18)
                                            : GSTheme.smokedGlassBase.opacity(0.42)
                                    )
                                }
                            }
                            .overlay {
                                Capsule()
                                    .stroke(
                                        isSelected
                                            ? GSTheme.lakeMist.opacity(0.85)
                                            : (isAutoHighlighted ? GSTheme.lakeMist.opacity(0.55) : Color.white.opacity(0.12)),
                                        lineWidth: 0.75
                                    )
                            }
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            // 严格对称三件套：左（成片复盘 / AI 暗房） · 中（液态玻璃浅湖蓝快门） · 右（配方 + 翻转镜头）
            HStack(alignment: .center) {
                // 左侧 94pt 固定宽度容器，保证快门绝对视觉居中
                HStack(spacing: 10) {
                    Button {
                        if camera.lastCapturedImage != nil {
                            showPreviewSheet = true
                        } else {
                            showDarkroomSheet = true
                        }
                    } label: {
                        Group {
                            if let img = camera.lastCapturedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                VStack(spacing: 2) {
                                    Image(systemName: "wand.and.stars")
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundColor(GSTheme.lakeMist)
                                    Text(loc.t("暗房", en: "Lab", ja: "暗室"))
                                        .font(.system(size: 8.5, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.82))
                                }
                            }
                        }
                        .frame(width: 48, height: 48)
                        .gsLiquidGlassCard(cornerRadius: 13, highlighted: camera.lastCapturedImage != nil, tintOpacity: 0.45, shadowRadius: 8)
                    }
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45)
                            .onEnded { _ in
                                showDarkroomSheet = true
                                AcousticHapticEngine.shared.playDialTick()
                            }
                    )

                    if camera.lastCapturedImage != nil {
                        Button {
                            showDarkroomSheet = true
                        } label: {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(GSTheme.lakeMist)
                                .frame(width: 36, height: 36)
                                .gsLiquidGlassCircle(tintOpacity: 0.44)
                        }
                    }
                }
                .frame(width: 96, alignment: .leading)

                Spacer()

                // 中央：独立订阅自动快门进度的液态玻璃浅湖蓝快门（避免 60fps 触发 ContentView 重绘）
                LiquidShutterContainer(
                    store: camera.overlayStore,
                    isOptimal: camera.isAIEnabled && camera.feedback.isOptimal,
                    isCapturing: camera.isCapturing,
                    countdownRemaining: camera.timerCountdownRemaining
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
        .padding(.top, 10)
        .padding(.bottom, 22)
        .background(
            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0.0),
                    .init(color: GSTheme.smokedGlassBase.opacity(0.32), location: 0.38),
                    .init(color: GSTheme.obsidianCanvas.opacity(0.72), location: 1.0)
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

    private func triggerFocusIndicator(at point: CGPoint) {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
            focusPoint = point
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            if focusPoint == point {
                withAnimation(.easeOut(duration: 0.25)) {
                    focusPoint = nil
                }
            }
        }
    }
}

/// 独立订阅 TrackingOverlayStore 的快门容器：使 0.6s 自动快门充能光弧以 60fps 丝滑绘制，且不触发 ContentView 主树重建
private struct LiquidShutterContainer: View {
    @ObservedObject var store: TrackingOverlayStore
    let isOptimal: Bool
    let isCapturing: Bool
    let countdownRemaining: Int
    let action: () -> Void

    var body: some View {
        GSLiquidShutterButton(
            isOptimal: isOptimal,
            isCapturing: isCapturing,
            countdownRemaining: countdownRemaining,
            autoShutterProgress: store.autoShutterProgress,
            action: action
        )
    }
}
