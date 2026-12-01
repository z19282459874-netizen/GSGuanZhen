import AVFoundation
import Combine
import Photos
import SwiftUI
import UIKit

/// 负责相机采集、实时帧流送检 AI 引擎、变焦对焦、拍照与相册保存
final class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published var feedback: CompositionFeedback = .initial
    @Published var preferredRule: CompositionRule = .auto {
        didSet {
            ruleLock.lock()
            lockedPreferredRule = preferredRule
            ruleLock.unlock()
        }
    }
    @Published var masterSelection: MasterSelectionMode = .auto {
        didSet {
            masterLock.lock()
            lockedMasterSelection = masterSelection
            masterLock.unlock()
        }
    }
    @Published var isMasterToneEnabled: Bool = true
    @Published var flashMode: AVCaptureDevice.FlashMode = .auto
    @Published var aspectRatioMode: AspectRatioMode = .full
    @Published var cameraPosition: AVCaptureDevice.Position = .back
    @Published var isGridVisible: Bool = true
    @Published var isAIEnabled: Bool = true {
        didSet {
            aiLock.lock()
            lockedAIEnabled = isAIEnabled
            aiLock.unlock()
            if !isAIEnabled {
                DispatchQueue.main.async {
                    self.feedback = .initial
                }
            }
        }
    }
    @Published var authorizationDenied: Bool = false
    @Published var isCapturing: Bool = false
    @Published var lastCapturedImage: UIImage?
    @Published var saveToastMessage: String?
    @Published var displayZoomFactor: CGFloat = 1.0
    @Published var minDisplayZoomFactor: CGFloat = 1.0
    @Published var maxDisplayZoomFactor: CGFloat = 10.0
    @Published var availableZoomPresets: [CGFloat] = [1.0, 2.0]

    private let sessionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.session")
    private let visionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.vision", qos: .userInitiated)

    private var videoInput: AVCaptureDeviceInput?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()

    private let visionAnalyzer = VisionAnalyzer()
    private let compositionEngine = CompositionEngine()
    private let motionManager = MotionManager()

    private var lastAnalysisTime: CFTimeInterval = 0
    private let analysisInterval: CFTimeInterval = 0.11 // 约 9 FPS，兼顾实时性与发热控制
    private var isAnalyzingFrame = false
    private var lastOptimalHapticTime: CFTimeInterval = 0
    private var previousOptimalState = false

    // 虚拟多摄设备中 1x 广角镜头对应的底层 videoZoomFactor（超广角三摄通常为 2.0）
    private var baseOneXZoomFactor: CGFloat = 1.0
    private var currentCameraPositionForVision: AVCaptureDevice.Position = .back

    private let ruleLock = NSLock()
    private var lockedPreferredRule: CompositionRule = .auto
    private let masterLock = NSLock()
    private var lockedMasterSelection: MasterSelectionMode = .auto
    private let aiLock = NSLock()
    private var lockedAIEnabled: Bool = true

    private var isConfigured = false

    func start() {
        checkPermissionAndConfigure()
        motionManager.start()
    }

    func stop() {
        motionManager.stop()
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    // MARK: - 权限与会话初始化

    private func checkPermissionAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStartSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.authorizationDenied = false
                        self?.configureAndStartSession()
                    } else {
                        self?.authorizationDenied = true
                    }
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async {
                self.authorizationDenied = true
            }
        @unknown default:
            break
        }
    }

    private func configureAndStartSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if !self.isConfigured {
                self.configureSessionLocked(position: self.cameraPosition)
                self.isConfigured = true
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    private func configureSessionLocked(position: AVCaptureDevice.Position) {
        session.beginConfiguration()
        session.sessionPreset = .photo

        if let currentInput = videoInput {
            session.removeInput(currentInput)
            videoInput = nil
        }

        guard let device = bestCameraDevice(for: position) else {
            session.commitConfiguration()
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
                videoInput = input
            }
        } catch {
            session.commitConfiguration()
            return
        }

        if !session.outputs.contains(videoOutput) {
            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: visionQueue)
            if session.canAddOutput(videoOutput) {
                session.addOutput(videoOutput)
            }
        }

        if !session.outputs.contains(photoOutput) {
            if session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
                photoOutput.maxPhotoQualityPrioritization = .quality
            }
        }

        configureZoomPresetsLocked(for: device, position: position)
        currentCameraPositionForVision = position
        session.commitConfiguration()

        visionQueue.async { [weak self] in
            self?.compositionEngine.reset()
        }
    }

    private func bestCameraDevice(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        if position == .back {
            let preferredTypes: [AVCaptureDevice.DeviceType] = [
                .builtInTripleCamera,
                .builtInDualWideCamera,
                .builtInDualCamera,
                .builtInWideAngleCamera
            ]
            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: preferredTypes,
                mediaType: .video,
                position: .back
            )
            if let first = discovery.devices.first {
                return first
            }
        }
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(for: .video)
    }

    private func configureZoomPresetsLocked(for device: AVCaptureDevice, position: AVCaptureDevice.Position) {
        let hwMin = device.minAvailableVideoZoomFactor
        let hwMax = device.maxAvailableVideoZoomFactor

        guard position == .back else {
            baseOneXZoomFactor = 1.0
            let frontMax = max(1.0, min(hwMax, 5.0))
            DispatchQueue.main.async {
                self.minDisplayZoomFactor = 1.0
                self.maxDisplayZoomFactor = frontMax
                self.availableZoomPresets = [1.0]
                self.displayZoomFactor = 1.0
            }
            return
        }

        // 读取虚拟多摄的所有物理镜头切换点（与 iPhone 原生相机倍率完全一致）
        let switches = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
        let hasUltraWide = device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera
        let oneX: CGFloat = (hasUltraWide && !switches.isEmpty) ? switches[0] : 1.0
        baseOneXZoomFactor = oneX

        // 提取真实的光学长焦倍率（例如 Pro 机型的 3x 或 5x，或双摄的 2x）
        var opticalTeleZoom: CGFloat? = nil
        if hasUltraWide, switches.count >= 2 {
            opticalTeleZoom = (switches[1] / oneX * 2.0).rounded() / 2.0
        } else if !hasUltraWide, let firstSwitch = switches.first {
            opticalTeleZoom = (firstSwitch / oneX * 2.0).rounded() / 2.0
        }

        // 与 iPhone 原生照片模式完全一致的最小 / 最大显示倍率
        let minDisplay = max(0.5, (hwMin / oneX * 10.0).rounded() / 10.0)
        let nativePhotoCap: CGFloat
        if let tele = opticalTeleZoom {
            if tele >= 4.5 {
                nativePhotoCap = 25.0   // 5x 潜望长焦机型（如 15 Pro Max / 16 Pro 系列）
            } else if tele >= 2.5 {
                nativePhotoCap = 15.0   // 3x 长焦机型（如 13/14/15 Pro）
            } else {
                nativePhotoCap = 10.0   // 2x 光学长焦机型
            }
        } else if hasUltraWide {
            nativePhotoCap = 10.0       // 广角+超广角双摄机型
        } else {
            nativePhotoCap = 5.0        // 单摄机型
        }
        let maxDisplay = max(1.0, min(hwMax / oneX, nativePhotoCap))

        // 默认切到 1x 广角
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = max(hwMin, min(oneX, hwMax))
            device.unlockForConfiguration()
        } catch {}

        // 组装本机原生焦段快捷预设（如 0.5 / 1 / 2 / 3 或 0.5 / 1 / 2 / 5）
        var presets: [CGFloat] = []
        if hasUltraWide { presets.append(minDisplay) }
        presets.append(1.0)
        if maxDisplay >= 2.0 {
            presets.append(2.0)
        }
        if let tele = opticalTeleZoom, tele >= 2.5, tele <= maxDisplay {
            presets.append(tele)
        }
        // 去重并升序
        var uniquePresets: [CGFloat] = []
        for p in presets.sorted() {
            if !uniquePresets.contains(where: { abs($0 - p) < 0.08 }) {
                uniquePresets.append(p)
            }
        }

        DispatchQueue.main.async {
            self.minDisplayZoomFactor = minDisplay
            self.maxDisplayZoomFactor = maxDisplay
            self.availableZoomPresets = uniquePresets
            self.displayZoomFactor = 1.0
        }
    }

    // MARK: - 交互控制

    /// 切换世界摄影大师（传 nil 恢复 AI 自动场景匹配大师；手选大师时自动联动推荐画幅）
    func selectMaster(_ master: MasterStyle?) {
        if let master {
            masterSelection = .manual(master)
            preferredRule = master.baseRule
            aspectRatioMode = master.preferredAspectRatio
        } else {
            masterSelection = .auto
            preferredRule = .auto
        }
    }

    func switchCamera() {
        let nextPosition: AVCaptureDevice.Position = (cameraPosition == .back) ? .front : .back
        DispatchQueue.main.async {
            self.cameraPosition = nextPosition
        }
        sessionQueue.async { [weak self] in
            self?.configureSessionLocked(position: nextPosition)
        }
    }

    func cycleFlashMode() {
        switch flashMode {
        case .auto: flashMode = .on
        case .on: flashMode = .off
        case .off: flashMode = .auto
        @unknown default: flashMode = .auto
        }
    }

    func setZoom(displayFactor: CGFloat, ramp: Bool = true) {
        let maxDisplay = maxDisplayZoomFactor
        sessionQueue.async { [weak self] in
            guard let self, let device = self.videoInput?.device else { return }
            let targetHardwareZoom = displayFactor * self.baseOneXZoomFactor
            let minZ = device.minAvailableVideoZoomFactor
            let maxZ = min(device.maxAvailableVideoZoomFactor, self.baseOneXZoomFactor * maxDisplay)
            let clamped = max(minZ, min(targetHardwareZoom, maxZ))

            do {
                try device.lockForConfiguration()
                if ramp {
                    device.ramp(toVideoZoomFactor: clamped, withRate: 10.0)
                } else {
                    device.cancelVideoZoomRamp()
                    device.videoZoomFactor = clamped
                }
                device.unlockForConfiguration()

                let shown = clamped / self.baseOneXZoomFactor
                DispatchQueue.main.async {
                    self.displayZoomFactor = shown
                }
            } catch {}
        }
    }

    func focus(at devicePoint: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = devicePoint
                    device.focusMode = .continuousAutoFocus
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func capturePhoto() {
        guard !isCapturing else { return }
        DispatchQueue.main.async {
            self.isCapturing = true
        }

        let currentFlash = flashMode
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let settings = AVCapturePhotoSettings()
            if self.photoOutput.supportedFlashModes.contains(currentFlash) {
                settings.flashMode = currentFlash
            }
            if let connection = self.photoOutput.connection(with: .video) {
                if #available(iOS 17.0, *) {
                    if connection.isVideoRotationAngleSupported(90) {
                        connection.videoRotationAngle = 90
                    }
                } else if connection.isVideoOrientationSupported {
                    connection.videoOrientation = .portrait
                }
                if self.cameraPosition == .front && connection.isVideoMirroringSupported {
                    connection.isVideoMirrored = true
                }
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func savePhotoToLibrary(_ data: Data) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                self?.showToast("未授予相册权限，无法保存照片")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }) { success, _ in
                self?.showToast(success ? "已保存到系统相册" : "保存失败，请重试")
            }
        }
    }

    private func showToast(_ message: String) {
        DispatchQueue.main.async {
            self.saveToastMessage = message
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
                if self?.saveToastMessage == message {
                    self?.saveToastMessage = nil
                }
            }
        }
    }
}

// MARK: - 实时视频帧分析代理

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        aiLock.lock()
        let aiActive = lockedAIEnabled
        aiLock.unlock()
        guard aiActive else { return }

        let now = CACurrentMediaTime()
        guard !isAnalyzingFrame, (now - lastAnalysisTime) >= analysisInterval else {
            return
        }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }

        isAnalyzingFrame = true
        lastAnalysisTime = now

        let orientation: CGImagePropertyOrientation = (currentCameraPositionForVision == .front)
            ? .leftMirrored
            : .right

        let visionResult = visionAnalyzer.analyze(pixelBuffer: pixelBuffer, orientation: orientation)
        let horizonStatus = motionManager.latestStatus

        ruleLock.lock()
        let rule = lockedPreferredRule
        ruleLock.unlock()

        masterLock.lock()
        let masterMode = lockedMasterSelection
        masterLock.unlock()

        let result = compositionEngine.evaluate(
            vision: visionResult,
            horizon: horizonStatus,
            preferredRule: rule,
            masterSelection: masterMode
        )

        isAnalyzingFrame = false

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.feedback = result

            // 刚进入“完美构图”时给一次柔和的触觉反馈（带 1.8 秒冷却）
            if result.isOptimal && !self.previousOptimalState {
                let t = CACurrentMediaTime()
                if t - self.lastOptimalHapticTime > 1.8 {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                    self.lastOptimalHapticTime = t
                }
            }
            self.previousOptimalState = result.isOptimal
        }
    }
}

// MARK: - 拍照回调代理

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isCapturing = false
        }

        guard error == nil, let data = photo.fileDataRepresentation() else {
            showToast("拍摄失败，请重试")
            return
        }

        let currentRatio = aspectRatioMode
        let applyTone = isMasterToneEnabled
        let tonePreset = feedback.activeMaster.tonePreset

        if let rawImage = UIImage(data: data) {
            let tonedImage = applyTone
                ? MasterToneProcessor.applyTone(to: rawImage, preset: tonePreset)
                : rawImage
            let finalImage = Self.cropImageIfNeeded(tonedImage, mode: currentRatio)
            let needsReencode = (currentRatio != .full) || (applyTone && tonePreset != .natural)
            let finalData = needsReencode
                ? (finalImage.jpegData(compressionQuality: 0.94) ?? data)
                : data

            DispatchQueue.main.async {
                self.lastCapturedImage = finalImage
            }
            savePhotoToLibrary(finalData)
        } else {
            savePhotoToLibrary(data)
        }
    }

    /// 宽画幅模式下自动居中裁切为 16:9 或 2.35:1 电影感成片
    private static func cropImageIfNeeded(_ image: UIImage, mode: AspectRatioMode) -> UIImage {
        guard let targetRatio = mode.targetRatio else { return image }

        // 先规范化方向，保证 CGImage 宽高与显示方向一致
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        let normalized = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }

        guard let cg = normalized.cgImage else { return image }
        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let cropHeight = min(height, width / targetRatio)
        let cropY = max(0, (height - cropHeight) / 2.0)
        let cropRect = CGRect(x: 0, y: cropY, width: width, height: cropHeight).integral

        guard let cropped = cg.cropping(to: cropRect) else { return normalized }
        return UIImage(cgImage: cropped, scale: 1.0, orientation: .up)
    }
}
