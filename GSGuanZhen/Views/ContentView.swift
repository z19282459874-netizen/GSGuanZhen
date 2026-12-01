import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraManager()

    @State private var focusPoint: CGPoint?
    @State private var showShutterFlash = false
    @State private var showPreviewSheet = false
    @State private var showMasterLibrary = false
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
            camera.start()
        }
        .onDisappear {
            camera.stop()
        }
        .sheet(isPresented: $showPreviewSheet) {
            if let img = camera.lastCapturedImage {
                PhotoPreviewSheet(image: img)
            }
        }
        .sheet(isPresented: $showMasterLibrary) {
            MasterLibrarySheet(camera: camera)
        }
    }

    // MARK: - 主相机取景与控制界面

    private var cameraInterfaceView: some View {
        ZStack {
            // 1. 全屏实时相机取景层（支持 60fps 硬件加速大师影调预览）
            CameraPreviewView(session: camera.session) { viewPoint, devicePoint in
                camera.focus(at: devicePoint)
                triggerFocusIndicator(at: viewPoint)
            }
            .masterTonePreview(
                preset: camera.feedback.activeMaster.tonePreset,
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

            // 2. 实时 AI 构图动态引导层（7 大当代构图 + 杂物穿帮警示 + 电影宽画幅遮幅）
            CompositionOverlayView(
                feedback: camera.feedback,
                aspectRatioMode: camera.aspectRatioMode,
                isGridVisible: camera.isGridVisible,
                isAIEnabled: camera.isAIEnabled,
                focusIndicatorPoint: focusPoint
            )
            .ignoresSafeArea()

            // 3. 拍照瞬间快门暗闪效果
            if showShutterFlash {
                Color.black
                    .opacity(0.65)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // 4. 上下 HUD 控件层
            VStack {
                GuidanceHUDView(camera: camera) {
                    showMasterLibrary = true
                }
                .padding(.top, 8)

                Spacer()

                // 保存成功 Toast 提示
                if let toast = camera.saveToastMessage {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .transition(.opacity)
                        .padding(.bottom, 8)
                }

                // 焦段快捷切换胶囊（0.5x / 1x / 2x）
                if camera.availableZoomPresets.count > 1 {
                    zoomPresetBar
                        .padding(.bottom, 10)
                }

                // 底部构图规则选择 + 快门栏
                bottomControlPanel
            }
        }
    }

    // MARK: - 焦段切换胶囊

    private var zoomPresetBar: some View {
        HStack(spacing: 8) {
            ForEach(camera.availableZoomPresets, id: \.self) { preset in
                let isSelected = abs(camera.displayZoomFactor - preset) < 0.22
                Button {
                    camera.setZoom(displayFactor: preset, ramp: true)
                    pinchStartZoom = preset
                } label: {
                    Text(formatZoom(preset))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(isSelected ? guideAccent : .white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(isSelected ? guideAccent.opacity(0.18) : Color.black.opacity(0.28))
                        .overlay(
                            Circle()
                                .stroke(isSelected ? guideAccent.opacity(0.75) : Color.clear, lineWidth: 0.85)
                        )
                        .clipShape(Circle())
                }
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.6))
        .clipShape(Capsule())
    }

    // MARK: - 底部控制栏

    /// 将当前题材相关的世界摄影大师排在最前，方便实拍时一秒横向切换对比同题材不同大师
    private var orderedQuickMasters: [MasterStyle] {
        let activeDomain = camera.feedback.activeMaster.domain
        let sameDomain = MasterPhotographyLibrary.allMasters.filter { $0.domain == activeDomain }
        let others = MasterPhotographyLibrary.allMasters.filter { $0.domain != activeDomain }
        return sameDomain + others
    }

    private var bottomControlPanel: some View {
        VStack(spacing: 14) {
            // 世界摄影大师快捷切换条（AI 自动匹配 + 24 位大师按当前题材智能排序 + 大师库）
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    // AI 自动匹配世界大师胶囊
                    let isAuto = camera.masterSelection.isAuto
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            camera.selectMaster(nil)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("AI 大师")
                                .font(.system(size: 11.5, weight: isAuto ? .bold : .medium))
                        }
                        .foregroundColor(isAuto ? deepInk : .white.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(isAuto ? guideAccent : Color.white.opacity(0.10))
                        .clipShape(Capsule())
                    }

                    // 全部大师库入口按钮
                    Button {
                        showMasterLibrary = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.grid.2x2")
                                .font(.system(size: 10, weight: .semibold))
                            Text("灵感库")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(guideAccent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(guideAccent.opacity(0.14))
                        .overlay(Capsule().stroke(guideAccent.opacity(0.42), lineWidth: 0.75))
                        .clipShape(Capsule())
                    }

                    // 各国大师快捷胶囊
                    ForEach(orderedQuickMasters) { master in
                        let isSelected = camera.masterSelection.manualMaster?.id == master.id
                        let isAutoHighlighted = isAuto && camera.feedback.activeMaster.id == master.id
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                camera.selectMaster(master)
                            }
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

            // 缩略图 / 快门 / 前后摄切换
            HStack {
                // 左：最近拍摄照片预览
                Button {
                    if camera.lastCapturedImage != nil {
                        showPreviewSheet = true
                    }
                } label: {
                    Group {
                        if let img = camera.lastCapturedImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: 20))
                                .foregroundColor(.white.opacity(0.55))
                        }
                    }
                    .frame(width: 50, height: 50)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.35), lineWidth: 1)
                    )
                }

                Spacer()

                // 中：冰川浅蓝呼吸快门按钮（AI 构图达标时外圈亮起纯净冰蓝微光）
                let isOptimal = camera.isAIEnabled && camera.feedback.isOptimal
                Button {
                    triggerCapture()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(isOptimal ? optimalColor : Color.white.opacity(0.92), lineWidth: isOptimal ? 3.5 : 3.0)
                            .frame(width: 74, height: 74)
                            .shadow(color: isOptimal ? optimalColor.opacity(0.75) : .clear, radius: 12)

                        Circle()
                            .fill(isOptimal ? optimalColor.opacity(0.95) : .white)
                            .frame(width: camera.isCapturing ? 54 : 60, height: camera.isCapturing ? 54 : 60)
                            .animation(.easeInOut(duration: 0.1), value: camera.isCapturing)
                    }
                }
                .disabled(camera.isCapturing)

                Spacer()

                // 右：切换前后摄像头
                Button {
                    camera.switchCamera()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(.white)
                        .frame(width: 50, height: 50)
                        .background(Color.white.opacity(0.15))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 34)
        }
        .padding(.top, 14)
        .padding(.bottom, 26)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.72)],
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
            Text("需要相机访问权限")
                .font(.title3.bold())
                .foregroundColor(.white)
            Text("请在「设置 → GS 观帧」中允许访问相机，以开启实时 AI 构图取景功能。")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button("前往系统设置") {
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

    private func triggerCapture() {
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()

        withAnimation(.easeOut(duration: 0.08)) {
            showShutterFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            withAnimation(.easeIn(duration: 0.14)) {
                showShutterFlash = false
            }
        }
        camera.capturePhoto()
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

    private func formatZoom(_ factor: CGFloat) -> String {
        if abs(factor - 0.5) < 0.05 {
            return ".5x"
        }
        return "\(Int(factor.rounded()))x"
    }
}
