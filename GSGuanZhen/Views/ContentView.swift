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

    private let optimalColor = Color(red: 0.44, green: 0.93, blue: 0.98)
    private let guideAccent = Color(red: 0.58, green: 0.84, blue: 1.00)
    private let deepInk = Color(red: 0.04, green: 0.12, blue: 0.22)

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

    // MARK: - 主相机取景与双层极简控制界面

    private var cameraInterfaceView: some View {
        ZStack {
            // 1. 全屏实时相机取景层（60fps 硬件加速 3D LUT / 大师影调预览 + 轻点对焦锁物体 + iPhone 16 侧边快门）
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

            // 1b. PRO 模式实时对焦峰值（冰蓝描边）与过曝斑马纹叠加层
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

            // 3. 倒计时自拍超大极简冰蓝数字
            if camera.timerCountdownRemaining > 0 {
                Text("\(camera.timerCountdownRemaining)")
                    .font(.system(size: 112, weight: .ultraLight, design: .rounded))
                    .foregroundColor(optimalColor)
                    .shadow(color: .black.opacity(0.6), radius: 16)
                    .allowsHitTesting(false)
            }

            // 4. 拍照瞬间快门暗闪效果
            if showShutterFlash {
                Color.black
                    .opacity(0.65)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 5. 上下 HUD 与双层 PRO 抽屉
            VStack(spacing: 8) {
                GuidanceHUDView(
                    camera: camera,
                    onOpenMasterLibrary: { showMasterLibrary = true },
                    onOpenRecipes: { showRecipeSheet = true }
                )
                .padding(.top, 8)

                // 可选实时冰川蓝 32 通道亮度直方图（右上悬浮）
                if camera.isHistogramVisible {
                    HStack {
                        Spacer()
                        LiveHistogramView(store: camera.overlayStore)
                            .padding(.trailing, 14)
                    }
                    .transition(.opacity)
                }

                Spacer()

                // 保存/配方加载 Toast 提示
                if let toast = camera.saveToastMessage {
                    Text(toast)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .transition(.opacity)
                }

                // 双层 PRO 专业抽屉（手动 M 档 / 32 套 3D LUT 与胶片光学 / 专业辅助）
                if camera.isProDrawerOpen {
                    ProControlsDrawerView(camera: camera)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // 原生全焦段变焦胶囊 + 冰川浅蓝精密光学轮盘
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
                    .padding(.bottom, 4)
                }

                // 底部世界大师快捷条 + 快门栏
                bottomControlPanel
            }
        }
    }

    // MARK: - 底部控制栏

    private var orderedQuickMasters: [MasterStyle] {
        let activeDomain = camera.feedback.activeMaster.domain
        let sameDomain = MasterPhotographyLibrary.allMasters.filter { $0.domain == activeDomain }
        let others = MasterPhotographyLibrary.allMasters.filter { $0.domain != activeDomain }
        return sameDomain + others
    }

    private var bottomControlPanel: some View {
        VStack(spacing: 14) {
            // 世界摄影大师 + 配方快捷切换条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    let isAuto = camera.masterSelection.isAuto
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            camera.selectMaster(nil)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(loc.t("AI 大师", en: "AI Auto", ja: "AI 自動"))
                                .font(.system(size: 11.5, weight: isAuto ? .bold : .medium))
                        }
                        .foregroundColor(isAuto ? deepInk : .white.opacity(0.85))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(isAuto ? guideAccent : Color.white.opacity(0.10))
                        .clipShape(Capsule())
                    }

                    // 配方 Recipe 快捷入口
                    Button {
                        showRecipeSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "qrcode")
                                .font(.system(size: 10, weight: .semibold))
                            Text(loc.t("配方", en: "Recipes", ja: "レシピ"))
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(guideAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(guideAccent.opacity(0.14))
                        .overlay(Capsule().stroke(guideAccent.opacity(0.42), lineWidth: 0.75))
                        .clipShape(Capsule())
                    }

                    // 全部大师库入口
                    Button {
                        showMasterLibrary = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.grid.2x2")
                                .font(.system(size: 10, weight: .semibold))
                            Text(loc.t("大师库", en: "Masters", ja: "巨匠"))
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.88))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.10))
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
                                    .font(.system(size: 11.5, weight: (isSelected || isAutoHighlighted) ? .semibold : .regular))
                                Text(master.domain.rawValue)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .opacity(0.70)
                            }
                            .foregroundColor(isSelected ? deepInk : .white.opacity(0.88))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                isSelected
                                    ? guideAccent
                                    : (isAutoHighlighted ? guideAccent.opacity(0.20) : Color.white.opacity(0.09))
                            )
                            .overlay(
                                Capsule()
                                    .stroke(isAutoHighlighted && !isSelected ? guideAccent.opacity(0.65) : Color.clear, lineWidth: 0.85)
                            )
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            // 左：AI 暗房 / 最近照片复盘  |  中：冰川浅蓝呼吸快门  |  右：切换前后摄
            HStack {
                Button {
                    if camera.lastCapturedImage != nil {
                        showPreviewSheet = true
                    } else {
                        showDarkroomSheet = true
                    }
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        Group {
                            if let img = camera.lastCapturedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                VStack(spacing: 2) {
                                    Image(systemName: "wand.and.stars")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundColor(guideAccent)
                                    Text(loc.t("暗房", en: "Lab", ja: "暗室"))
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundColor(.white.opacity(0.75))
                                }
                            }
                        }
                        .frame(width: 50, height: 50)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(guideAccent.opacity(0.45), lineWidth: 1)
                        )
                    }
                }

                Spacer()

                // 冰川浅蓝呼吸快门（带倒计时取消 & 自动快门充能提示）
                let isOptimal = camera.isAIEnabled && camera.feedback.isOptimal
                Button {
                    camera.requestCapturePhoto()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(isOptimal ? optimalColor : Color.white.opacity(0.92), lineWidth: isOptimal ? 3.5 : 3.0)
                            .frame(width: 74, height: 74)
                            .shadow(color: isOptimal ? optimalColor.opacity(0.75) : .clear, radius: 12)

                        if camera.timerCountdownRemaining > 0 {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(optimalColor)
                                .frame(width: 28, height: 28)
                        } else {
                            Circle()
                                .fill(isOptimal ? optimalColor.opacity(0.95) : .white)
                                .frame(width: camera.isCapturing ? 54 : 60, height: camera.isCapturing ? 54 : 60)
                                .animation(.easeInOut(duration: 0.1), value: camera.isCapturing)
                        }
                    }
                }
                .disabled(camera.isCapturing)

                Spacer()

                // 右：AI 暗房直通（长按）或前后摄切换（点击）
                HStack(spacing: 10) {
                    Button {
                        showDarkroomSheet = true
                    } label: {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(guideAccent)
                            .frame(width: 38, height: 38)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Circle())
                    }

                    Button {
                        camera.switchCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 26)
        }
        .padding(.top, 12)
        .padding(.bottom, 24)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.76)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 无相机权限引导页

    private var permissionDeniedView: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(guideAccent)
            Text(loc.t("需要相机访问权限", en: "Camera Access Required", ja: "カメラへのアクセスが必要です"))
                .font(.title3.bold())
                .foregroundColor(.white)
            Text(loc.t("请在「设置 → GS 观帧」中允许访问相机，以开启实时 AI 构图取景功能。", en: "Please enable Camera access in Settings for GS Frame.", ja: "設定からカメラアクセスを許可してください。"))
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button(loc.t("前往系统设置", en: "Open Settings", ja: "設定を開く")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.headline)
            .foregroundColor(.black)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(guideAccent)
            .clipShape(Capsule())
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
        withAnimation(.easeOut(duration: 0.15)) {
            focusPoint = point
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            if focusPoint == point {
                withAnimation(.easeOut(duration: 0.25)) {
                    focusPoint = nil
                }
            }
        }
    }
}
