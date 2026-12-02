import AVFoundation
import Combine
import Photos
import SwiftUI
import UIKit

/// GS 观帧 / GS Frame v4.0 旗舰相机核心引擎：
/// - 独立高频 TrackingOverlayStore 状态解耦（0 卡顿）
/// - 智能机型算力适配 + iPhone 16+ Camera Control 侧边按钮原生联动（Zoom / EV / 大师 / 32 LUT）
/// - PRO 手动 M 档（ISO / 快门 / 色温 WB / 手动对焦 MF / 实时对焦峰值 / 斑马纹 / 32 通道直方图）
/// - 6 大画幅 + 32 套 3D LUT + 胶片颗粒/光晕/暗角 + 4 款水印相框 + 0.6s 自动快门 + 倒计时 + 48MP/ProRAW
final class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()
    /// 独立高频状态仓库，仅供取景覆盖层和直方图监听，避免触发 ContentView 整页重绘
    let overlayStore = TrackingOverlayStore()

    // MARK: - 主 UI 状态（低频更新）
    @Published var feedback: CompositionFeedback = .initial
    @Published var preferredRule: CompositionRule = .auto {
        didSet {
            stateLock.lock()
            lockedPreferredRule = preferredRule
            stateLock.unlock()
        }
    }
    @Published var masterSelection: MasterSelectionMode = .auto {
        didSet {
            stateLock.lock()
            lockedMasterSelection = masterSelection
            stateLock.unlock()
        }
    }
    @Published var isMasterToneEnabled: Bool = true
    /// 手动选择的 3D LUT ID（nil 表示自动跟随当前世界大师专属影调）
    @Published var selectedLUTID: String? = nil
    @Published var filmOptics: FilmOpticsSettings = .subtle
    @Published var watermarkStyle: WatermarkFrameStyle = .none
    @Published var shutterSound: ShutterSoundProfile = .leicaM

    @Published var flashMode: AVCaptureDevice.FlashMode = .auto
    @Published var aspectRatioMode: AspectRatioMode = .full {
        didSet {
            stateLock.lock()
            lockedAspectRatioMode = aspectRatioMode
            stateLock.unlock()
        }
    }
    @Published var cameraPosition: AVCaptureDevice.Position = .back
    @Published var isGridVisible: Bool = true
    @Published var isAIEnabled: Bool = true {
        didSet {
            stateLock.lock()
            lockedAIEnabled = isAIEnabled
            stateLock.unlock()
            if !isAIEnabled {
                DispatchQueue.main.async {
                    self.feedback = .initial
                    self.overlayStore.reset()
                }
            }
        }
    }
    @Published var authorizationDenied: Bool = false
    @Published var isCapturing: Bool = false
    @Published var lastCapturedImage: UIImage?
    @Published var lastCapturedMetadata: CapturedPhotoMetadata?
    @Published var saveToastMessage: String?

    // MARK: - 变焦与焦段状态
    @Published var displayZoomFactor: CGFloat = 1.0 {
        didSet {
            stateLock.lock()
            lockedDisplayZoomFactor = displayZoomFactor
            stateLock.unlock()
        }
    }
    @Published var minDisplayZoomFactor: CGFloat = 1.0
    @Published var maxDisplayZoomFactor: CGFloat = 10.0
    @Published var availableZoomPresets: [CGFloat] = [1.0, 2.0]

    // MARK: - PRO 专业手动 M 档与拍摄控制状态
    @Published var isProDrawerOpen: Bool = false
    @Published var exposureBias: Float = 0.0
    @Published var isHistogramVisible: Bool = false
    @Published var isAutoShutterEnabled: Bool = false {
        didSet {
            if !isAutoShutterEnabled {
                optimalHoldStartTime = nil
                DispatchQueue.main.async { self.overlayStore.autoShutterProgress = 0 }
            }
        }
    }
    @Published var selfTimerMode: SelfTimerMode = .off
    @Published var timerCountdownRemaining: Int = 0
    @Published var isHighRes48MPEnabled: Bool = false
    @Published var isProRAWEnabled: Bool = false

    @Published var isFocusPeakingEnabled: Bool = false {
        didSet {
            stateLock.lock()
            lockedFocusPeaking = isFocusPeakingEnabled
            stateLock.unlock()
            if !isFocusPeakingEnabled && !isZebraEnabled {
                DispatchQueue.main.async { self.proAssistOverlayImage = nil }
            }
        }
    }
    @Published var isZebraEnabled: Bool = false {
        didSet {
            stateLock.lock()
            lockedZebra = isZebraEnabled
            stateLock.unlock()
            if !isFocusPeakingEnabled && !isZebraEnabled {
                DispatchQueue.main.async { self.proAssistOverlayImage = nil }
            }
        }
    }
    @Published var proAssistOverlayImage: UIImage? = nil

    // 手动曝光 / 对焦 / 白平衡
    @Published var isManualExposure: Bool = false
    @Published var manualISO: Float = 100
    @Published var minSupportedISO: Float = 32
    @Published var maxSupportedISO: Float = 3200
    /// 手动快门速度（单位：秒，默认 1/120s）
    @Published var manualShutterSeconds: Double = 1.0 / 120.0
    @Published var isManualFocus: Bool = false
    @Published var manualLensPosition: Float = 0.5
    @Published var isManualWB: Bool = false
    @Published var manualWBKelvin: Float = 5500

    /// 硬件自动快门/拍后闪烁触发回调（供 ContentView 联动闪屏）
    var onShutterFired: (() -> Void)?

    // MARK: - 内部管线成员
    private let sessionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.session")
    private let visionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.vision", qos: .userInitiated)
    private let controlsQueue = DispatchQueue(label: "com.gs.guanzhen.camera.controls")

    private var videoInput: AVCaptureDeviceInput?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()

    private let visionAnalyzer = VisionAnalyzer()
    private let compositionEngine = CompositionEngine()
    private let motionManager = MotionManager()

    private var lastFrameProcessTime: CFTimeInterval = 0
    private var lastHUDPublishTime: CFTimeInterval = 0
    private var lastProAssistTime: CFTimeInterval = 0
    private var isAnalyzingFrame = false
    private var lastOptimalHapticTime: CFTimeInterval = 0
    private var previousOptimalState = false
    private var optimalHoldStartTime: CFTimeInterval? = nil
    private var lastAutoShutterTime: CFTimeInterval = 0
    private var countdownWorkItem: DispatchWorkItem? = nil

    private var baseOneXZoomFactor: CGFloat = 1.0
    private var currentCameraPositionForVision: AVCaptureDevice.Position = .back
    private var isConfigured = false

    private let stateLock = NSLock()
    private var lockedPreferredRule: CompositionRule = .auto
    private var lockedMasterSelection: MasterSelectionMode = .auto
    private var lockedAspectRatioMode: AspectRatioMode = .full
    private var lockedDisplayZoomFactor: CGFloat = 1.0
    private var lockedAIEnabled: Bool = true
    private var lockedFocusPeaking: Bool = false
    private var lockedZebra: Bool = false

    /// 实时曝光读数缓存（用于 EXIF 与水印）
    private var liveISO: Int = 100
    private var liveShutterLabel: String = "1/120s"
    private var liveApertureLabel: String = "f/1.8"

    // MARK: - 生命周期

    func start() {
        checkPermissionAndConfigure()
        motionManager.start()
    }

    func stop() {
        cancelTimerCountdown()
        motionManager.stop()
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    var activeLUTDisplayName: String {
        if let id = selectedLUTID, let lut = FilmLUTLibrary.lut(by: id) {
            return lut.localizedName
        }
        if let autoID = FilmLUTLibrary.lutID(for: feedback.activeMaster.tonePreset),
           let lut = FilmLUTLibrary.lut(by: autoID) {
            return lut.localizedName
        }
        return LocalizationManager.shared.t("自然原色", en: "Natural", ja: "ナチュラル")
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

        // Pro 机型解锁 Apple ProRAW 能力
        if photoOutput.isAppleProRAWSupported {
            photoOutput.isAppleProRAWEnabled = true
        }

        // 读取该传感器的 ISO 范围与光圈值
        let minISO = device.activeFormat.minISO
        let maxISO = min(device.activeFormat.maxISO, 6400)
        let apertureVal = device.lensAperture
        liveApertureLabel = String(format: "f/%.1f", apertureVal)

        DispatchQueue.main.async {
            self.minSupportedISO = minISO
            self.maxSupportedISO = maxISO
            self.manualISO = max(minISO, min(100, maxISO))
            self.exposureBias = 0.0
            self.isManualExposure = false
            self.isManualFocus = false
            self.isManualWB = false
        }

        configureZoomPresetsLocked(for: device, position: position)
        configureCameraControlsLocked(for: device)
        currentCameraPositionForVision = position
        session.commitConfiguration()

        visionQueue.async { [weak self] in
            self?.visionAnalyzer.reset()
            self?.compositionEngine.reset()
        }
        DispatchQueue.main.async {
            self.overlayStore.reset()
        }
    }

    /// iPhone 16 及以上侧边「相机控制按钮（Camera Control）」原生联动（iOS 18+）
    private func configureCameraControlsLocked(for device: AVCaptureDevice) {
        guard #available(iOS 18.0, *), session.supportsControls else { return }

        // 先移除旧控制项
        for existing in session.controls {
            session.removeControl(existing)
        }

        session.setControlsDelegate(self, queue: controlsQueue)

        // 1. 默认轻按滑动：原生无级变焦滑块
        let zoomSlider = AVCaptureSystemZoomSlider(device: device) { [weak self] factor in
            guard let self else { return }
            let shown = factor / max(0.1, self.baseOneXZoomFactor)
            DispatchQueue.main.async {
                self.displayZoomFactor = shown
            }
        }

        // 2. 轻按两下切换 1：曝光补偿 EV 滑块
        let evSlider = AVCaptureSystemExposureBiasSlider(device: device) { [weak self] bias in
            DispatchQueue.main.async {
                self?.exposureBias = bias
            }
        }

        // 3. 轻按两下切换 2：世界摄影大师流派滚轮
        let masterNames = [LocalizationManager.shared.t("AI 自动大师", en: "AI Auto Master", ja: "AI 自動巨匠")] +
            MasterPhotographyLibrary.allMasters.map(\.name)
        let masterPicker = AVCaptureIndexPicker(
            LocalizationManager.shared.t("大师流派", en: "Master Style", ja: "巨匠スタイル"),
            symbolName: "sparkles",
            localizedIndexTitles: masterNames
        )
        masterPicker.setActionQueue(DispatchQueue.main) { [weak self] index in
            guard let self else { return }
            if index == 0 {
                self.selectMaster(nil)
            } else if index - 1 < MasterPhotographyLibrary.allMasters.count {
                self.selectMaster(MasterPhotographyLibrary.allMasters[index - 1])
            }
            AcousticHapticEngine.shared.playDialTick()
        }

        // 4. 轻按两下切换 3：32 套电影 3D LUT 色彩滚轮
        let lutNames = [LocalizationManager.shared.t("跟随大师", en: "Follow Master", ja: "巨匠連動")] +
            FilmLUTLibrary.allLUTs.map(\.localizedName)
        let lutPicker = AVCaptureIndexPicker(
            LocalizationManager.shared.t("电影 LUT", en: "3D LUT", ja: "シネマLUT"),
            symbolName: "camera.filters",
            localizedIndexTitles: lutNames
        )
        lutPicker.setActionQueue(DispatchQueue.main) { [weak self] index in
            guard let self else { return }
            if index == 0 {
                self.selectedLUTID = nil
            } else if index - 1 < FilmLUTLibrary.allLUTs.count {
                self.selectedLUTID = FilmLUTLibrary.allLUTs[index - 1].id
                self.isMasterToneEnabled = true
            }
            AcousticHapticEngine.shared.playDialTick()
        }

        let controls: [AVCaptureControl] = [zoomSlider, evSlider, masterPicker, lutPicker]
        for control in controls where session.canAddControl(control) {
            session.addControl(control)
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

        let switches = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
        let hasUltraWide = device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera
        let oneX: CGFloat = (hasUltraWide && !switches.isEmpty) ? switches[0] : 1.0
        baseOneXZoomFactor = oneX

        var opticalTeleZoom: CGFloat? = nil
        if hasUltraWide, switches.count >= 2 {
            opticalTeleZoom = (switches[1] / oneX * 2.0).rounded() / 2.0
        } else if !hasUltraWide, let firstSwitch = switches.first {
            opticalTeleZoom = (firstSwitch / oneX * 2.0).rounded() / 2.0
        }

        let minDisplay = max(0.5, (hwMin / oneX * 10.0).rounded() / 10.0)
        let nativePhotoCap: CGFloat
        if let tele = opticalTeleZoom {
            if tele >= 4.5 {
                nativePhotoCap = 25.0
            } else if tele >= 2.5 {
                nativePhotoCap = 15.0
            } else {
                nativePhotoCap = 10.0
            }
        } else if hasUltraWide {
            nativePhotoCap = 10.0
        } else {
            nativePhotoCap = 5.0
        }
        let maxDisplay = max(1.0, min(hwMax / oneX, nativePhotoCap))

        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = max(hwMin, min(oneX, hwMax))
            device.unlockForConfiguration()
        } catch {}

        var presets: [CGFloat] = []
        if hasUltraWide { presets.append(minDisplay) }
        presets.append(1.0)
        if maxDisplay >= 2.0 { presets.append(2.0) }
        if let tele = opticalTeleZoom, tele >= 2.5, tele <= maxDisplay {
            presets.append(tele)
        }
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

    // MARK: - 交互控制（大师、配方、变焦、对焦锁目标、手动 M 档）

    func selectMaster(_ master: MasterStyle?) {
        if let master {
            masterSelection = .manual(master)
            preferredRule = master.baseRule
            aspectRatioMode = master.preferredAspectRatio
            selectedLUTID = nil // 自动切到该大师专属 3D LUT
        } else {
            masterSelection = .auto
            preferredRule = .auto
        }
    }

    /// 一键套用完整摄影配方（Recipe）
    func applyRecipe(_ recipe: PhotographyRecipe) {
        if let masterID = recipe.masterID,
           let master = MasterPhotographyLibrary.allMasters.first(where: { $0.id == masterID }) {
            masterSelection = .manual(master)
            preferredRule = master.baseRule
        } else {
            masterSelection = .auto
            preferredRule = .auto
        }
        selectedLUTID = recipe.lutID
        isMasterToneEnabled = true
        filmOptics = recipe.optics
        aspectRatioMode = recipe.aspectRatio
        watermarkStyle = recipe.watermarkStyle
        AcousticHapticEngine.shared.playFocusLock()
        showToast(LocalizationManager.shared.t("已载入配方：\(recipe.name)", en: "Recipe loaded: \(recipe.name)", ja: "レシピ適用：\(recipe.name)"))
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

    /// 轻点取景画面：对焦测光 + 若开启 AI 自动将 60fps 硬件光流锁定至点中的物体
    func focusAndLock(at devicePoint: CGPoint, normalizedPortraitPoint: CGPoint) {
        AcousticHapticEngine.shared.playFocusLock()

        sessionQueue.async { [weak self] in
            guard let self, let device = self.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if !self.isManualFocus && device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = devicePoint
                    device.focusMode = .continuousAutoFocus
                }
                if !self.isManualExposure && device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {}
        }

        if isAIEnabled {
            let visibleRect = overlayStore.visibleSensorRect
            visionQueue.async { [weak self] in
                guard let self else { return }
                let lockedName = self.visionAnalyzer.lockObject(
                    atScreenPoint: normalizedPortraitPoint,
                    visibleSensorRect: visibleRect
                )
                DispatchQueue.main.async {
                    self.overlayStore.isTargetLocked = (lockedName != nil)
                    self.overlayStore.lockedTargetLabel = lockedName
                    self.overlayStore.subjectLabel = lockedName
                }
            }
        }
    }

    func unlockTrackedTarget() {
        visionQueue.async { [weak self] in
            self?.visionAnalyzer.unlockObject()
            self?.compositionEngine.reset()
        }
        DispatchQueue.main.async {
            self.overlayStore.isTargetLocked = false
            self.overlayStore.lockedTargetLabel = nil
        }
        AcousticHapticEngine.shared.playDialTick()
    }

    // MARK: - PRO 专业手动 M 档控制（EV / ISO / 快门 / 手动对焦 MF / 色温 WB）

    func setExposureBias(_ bias: Float) {
        let clamped = max(-2.0, min(2.0, bias))
        exposureBias = clamped
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                let hwBias = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, clamped))
                if device.exposureMode == .custom {
                    device.exposureMode = .continuousAutoExposure
                }
                device.setExposureTargetBias(hwBias, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func applyManualExposure(iso: Float, shutterSeconds: Double) {
        isManualExposure = true
        manualISO = iso
        manualShutterSeconds = shutterSeconds
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device,
                  device.isExposureModeSupported(.custom) else { return }
            do {
                try device.lockForConfiguration()
                let safeISO = max(device.activeFormat.minISO, min(device.activeFormat.maxISO, iso))
                let minSec = CMTimeGetSeconds(device.activeFormat.minExposureDuration)
                let maxSec = min(1.0, CMTimeGetSeconds(device.activeFormat.maxExposureDuration))
                let safeSec = max(minSec, min(maxSec, shutterSeconds))
                let duration = CMTimeMakeWithSeconds(safeSec, preferredTimescale: 1_000_000)
                device.setExposureModeCustom(duration: duration, iso: safeISO, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func resetAutoExposure() {
        isManualExposure = false
        exposureBias = 0
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                device.setExposureTargetBias(0, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func applyManualFocus(lensPosition: Float) {
        let clamped = max(0.0, min(1.0, lensPosition))
        isManualFocus = true
        manualLensPosition = clamped
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device,
                  device.isLockingFocusWithCustomLensPositionSupported else { return }
            do {
                try device.lockForConfiguration()
                device.setFocusModeLocked(lensPosition: clamped, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func resetAutoFocus() {
        isManualFocus = false
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func applyManualWhiteBalance(kelvin: Float) {
        let clamped = max(2800, min(8000, kelvin))
        isManualWB = true
        manualWBKelvin = clamped
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device,
                  device.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return }
            do {
                try device.lockForConfiguration()
                let tempTint = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: clamped, tint: 0)
                var gains = device.deviceWhiteBalanceGains(for: tempTint)
                let maxGain = device.maxWhiteBalanceGain
                gains.redGain = max(1.0, min(maxGain, gains.redGain))
                gains.greenGain = max(1.0, min(maxGain, gains.greenGain))
                gains.blueGain = max(1.0, min(maxGain, gains.blueGain))
                device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func resetAutoWhiteBalance() {
        isManualWB = false
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    // MARK: - 拍照（支持倒计时自拍、机械快门音效、48MP/ProRAW 与完整胶片水印成片）

    func requestCapturePhoto() {
        if timerCountdownRemaining > 0 {
            cancelTimerCountdown()
            return
        }
        guard !isCapturing else { return }

        if selfTimerMode == .off {
            capturePhotoImmediate()
        } else {
            startTimerCountdown(seconds: selfTimerMode.rawValue)
        }
    }

    private func startTimerCountdown(seconds: Int) {
        timerCountdownRemaining = seconds
        AcousticHapticEngine.shared.playDialTick()
        scheduleNextCountdownTick(remaining: seconds)
    }

    private func scheduleNextCountdownTick(remaining: Int) {
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let next = remaining - 1
            if next <= 0 {
                self.timerCountdownRemaining = 0
                self.capturePhotoImmediate()
            } else {
                self.timerCountdownRemaining = next
                AcousticHapticEngine.shared.playDialTick()
                self.scheduleNextCountdownTick(remaining: next)
            }
        }
        countdownWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
    }

    func cancelTimerCountdown() {
        countdownWorkItem?.cancel()
        countdownWorkItem = nil
        DispatchQueue.main.async {
            self.timerCountdownRemaining = 0
        }
    }

    func capturePhotoImmediate() {
        guard !isCapturing else { return }
        DispatchQueue.main.async {
            self.isCapturing = true
            self.onShutterFired?()
            AcousticHapticEngine.shared.playShutter(profile: self.shutterSound)
        }

        let currentFlash = flashMode
        let want48MP = isHighRes48MPEnabled && DeviceCapabilityManager.shared.supports48MP
        let wantProRAW = isProRAWEnabled && DeviceCapabilityManager.shared.supportsProRAW

        sessionQueue.async { [weak self] in
            guard let self else { return }

            // 抓取拍照瞬间的实时曝光参数用于水印与 AI 复盘卡片
            if let dev = self.videoInput?.device {
                self.liveISO = Int(dev.iso.rounded())
                let sec = CMTimeGetSeconds(dev.exposureDuration)
                if sec > 0 && sec < 0.5 {
                    self.liveShutterLabel = "1/\(max(1, Int((1.0 / sec).rounded())))s"
                } else {
                    self.liveShutterLabel = String(format: "%.1fs", max(0.1, sec))
                }
                self.liveApertureLabel = String(format: "f/%.1f", dev.lensAperture)
            }

            let settings: AVCapturePhotoSettings
            if wantProRAW,
               let rawFormat = self.photoOutput.availableRawPhotoPixelFormatTypes.first(where: {
                   AVCapturePhotoOutput.isAppleProRAWPixelFormat($0)
               }) {
                settings = AVCapturePhotoSettings(
                    rawPixelFormatType: rawFormat,
                    processedFormat: [AVVideoCodecKey: AVVideoCodecType.jpeg]
                )
            } else {
                settings = AVCapturePhotoSettings()
            }

            if want48MP, #available(iOS 16.0, *), let device = self.videoInput?.device {
                let dims = device.activeFormat.supportedMaxPhotoDimensions
                if let maxDim = dims.max(by: { ($0.width * $0.height) < ($1.width * $1.height) }) {
                    self.photoOutput.maxPhotoDimensions = maxDim
                    settings.maxPhotoDimensions = maxDim
                }
            }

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

    func savePhotoToLibrary(_ data: Data, customToast: String? = nil) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                self?.showToast(LocalizationManager.shared.t("未授予相册权限，无法保存", en: "Photo Library permission required", ja: "写真ライブラリ権限が必要です"))
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }) { success, _ in
                let loc = LocalizationManager.shared
                let msg = customToast ?? (success
                    ? loc.t("已保存到系统相册", en: "Saved to Photos", ja: "写真に保存しました")
                    : loc.t("保存失败，请重试", en: "Save failed", ja: "保存に失敗しました"))
                self?.showToast(msg)
            }
        }
    }

    func showToast(_ message: String) {
        DispatchQueue.main.async {
            self.saveToastMessage = message
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                if self?.saveToastMessage == message {
                    self?.saveToastMessage = nil
                }
            }
        }
    }
}

// MARK: - iOS 18+ Camera Control Delegate

@available(iOS 18.0, *)
extension CameraManager: AVCaptureSessionControlsDelegate {
    func sessionControlsDidBecomeActive(_ session: AVCaptureSession) {}
    func sessionControlsWillEnterFullscreenAppearance(_ session: AVCaptureSession) {}
    func sessionControlsWillExitFullscreenAppearance(_ session: AVCaptureSession) {}
    func sessionControlsDidBecomeInactive(_ session: AVCaptureSession) {}
}

// MARK: - 实时视频帧分析代理（60fps 光流解耦 + 对焦峰值/斑马纹 + 自动快门）

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        stateLock.lock()
        let aiActive = lockedAIEnabled
        let wantPeaking = lockedFocusPeaking
        let wantZebra = lockedZebra
        let rule = lockedPreferredRule
        let masterMode = lockedMasterSelection
        let ratioMode = lockedAspectRatioMode
        let currentZoom = lockedDisplayZoomFactor
        stateLock.unlock()

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = CACurrentMediaTime()
        let orientation: CGImagePropertyOrientation = (currentCameraPositionForVision == .front)
            ? .leftMirrored
            : .right

        // PRO 模式实时对焦峰值 & 过曝斑马纹（~12fps，独立轻量渲染）
        if (wantPeaking || wantZebra) && (now - lastProAssistTime >= 0.08) {
            lastProAssistTime = now
            let assistImg = visionAnalyzer.lightAnalyzer.renderProAssistOverlay(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                focusPeaking: wantPeaking,
                zebraStripes: wantZebra
            )
            DispatchQueue.main.async { [weak self] in
                self?.proAssistOverlayImage = assistImg
            }
        }

        guard aiActive else { return }
        let tier = DeviceCapabilityManager.shared.performanceTier
        guard !isAnalyzingFrame, (now - lastFrameProcessTime) >= tier.trackingInterval else {
            return
        }

        isAnalyzingFrame = true
        lastFrameProcessTime = now

        let visibleSensorRect = overlayStore.visibleSensorRect
        let previewSize = overlayStore.previewBoundsSize
        let activeFrameRect = TrackingOverlayStore.activeFrameRect(for: ratioMode, screenSize: previewSize)
        let motionSnapshot = motionManager.latestSnapshot

        let visionResult = visionAnalyzer.analyze(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            visibleSensorRect: visibleSensorRect,
            motion: motionSnapshot,
            zoomFactor: currentZoom
        )

        let result = compositionEngine.evaluate(
            vision: visionResult,
            horizon: motionSnapshot.horizon,
            preferredRule: rule,
            masterSelection: masterMode,
            activeFrameRect: activeFrameRect
        )

        isAnalyzingFrame = false

        // 1. 高频（30–60fps）仅推送几何与直方图至独立 TrackingOverlayStore（不触发 ContentView 整页重绘！）
        let shouldPublishHUD = (now - lastHUDPublishTime) >= 0.14
        if shouldPublishHUD {
            lastHUDPublishTime = now
        }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let store = self.overlayStore
            store.subjectRect = result.subjectRect
            store.subjectAnchor = result.subjectAnchor
            store.targetAnchor = result.targetAnchor
            store.framingBox = result.framingBox
            store.horizon = result.horizon
            store.isOptimal = result.isOptimal
            store.isTargetLocked = result.isTargetLocked
            store.lockedTargetLabel = result.lockedTargetLabel
            store.subjectLabel = result.subjectLabel
            store.spiralOrientation = result.spiralOrientation
            store.gazeDirection = result.gazeDirection
            store.clutterEdges = result.lighting.clutterEdges
            store.portraitPose = result.portraitPose
            store.activeOverlayGeometry = result.activeMaster.overlayGeometry
            store.appliedRule = result.appliedRule
            store.histogramBins = result.lighting.histogramBins
            store.yoloCandidates = visionResult.yoloObjects

            if shouldPublishHUD {
                self.feedback = result
            }

            // 构图达标清脆触觉提示
            if result.isOptimal && !self.previousOptimalState {
                let t = CACurrentMediaTime()
                if t - self.lastOptimalHapticTime > 1.8 {
                    AcousticHapticEngine.shared.playOptimalCue()
                    self.lastOptimalHapticTime = t
                }
            }
            self.previousOptimalState = result.isOptimal

            // 构图完美 0.6s 自动快门逻辑
            if self.isAutoShutterEnabled && !self.isCapturing && self.timerCountdownRemaining == 0 {
                let t = CACurrentMediaTime()
                if result.isOptimal && result.horizon.isLevel && (t - self.lastAutoShutterTime > 2.8) {
                    if self.optimalHoldStartTime == nil {
                        self.optimalHoldStartTime = t
                    }
                    let held = t - (self.optimalHoldStartTime ?? t)
                    let progress = min(1.0, held / 0.60)
                    store.autoShutterProgress = progress
                    if held >= 0.60 {
                        self.optimalHoldStartTime = nil
                        self.lastAutoShutterTime = t
                        store.autoShutterProgress = 0.0
                        self.capturePhotoImmediate()
                    }
                } else {
                    self.optimalHoldStartTime = nil
                    if store.autoShutterProgress > 0 {
                        store.autoShutterProgress = 0.0
                    }
                }
            }
        }
    }
}

// MARK: - 拍照回调代理（3D LUT + 胶片光学 + 6 画幅 + 4 款高定水印相框 + AI 复盘元数据）

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        // 若启用了 ProRAW，先将原始 DNG 直接存入系统相册保留 12/14-bit 后期空间
        if photo.isRawPhoto, let rawData = photo.fileDataRepresentation() {
            savePhotoToLibrary(rawData, customToast: LocalizationManager.shared.t("ProRAW (DNG) 已存入相册", en: "ProRAW (DNG) Saved", ja: "ProRAW (DNG) 保存完了"))
            return
        }

        DispatchQueue.main.async {
            self.isCapturing = false
        }

        guard error == nil, let data = photo.fileDataRepresentation() else {
            showToast(LocalizationManager.shared.t("拍摄失败，请重试", en: "Capture failed", ja: "撮影に失敗しました"))
            return
        }

        let currentRatio = aspectRatioMode
        let applyTone = isMasterToneEnabled
        let activeMaster = feedback.activeMaster
        let lutID = selectedLUTID
        let optics = filmOptics
        let frameStyle = watermarkStyle
        let score = feedback.score
        let critique = feedback.portraitPose.cueText ?? activeMaster.shootingTip
        let focalMM = Int((24.0 * displayZoomFactor).rounded())

        let metadata = CapturedPhotoMetadata(
            deviceName: DeviceCapabilityManager.shared.watermarkDeviceName,
            focalLengthMM: focalMM,
            aperture: liveApertureLabel,
            shutterSpeed: liveShutterLabel,
            iso: liveISO,
            masterName: activeMaster.name,
            lutName: activeLUTDisplayName,
            compositionScore: score,
            masterCritique: critique,
            aspectRatio: currentRatio,
            timestamp: Date()
        )

        if let rawImage = UIImage(data: data) {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                let gradedImage = MasterToneProcessor.processCapturedImage(
                    rawImage,
                    lutID: lutID,
                    fallbackPreset: activeMaster.tonePreset,
                    optics: optics,
                    aspectRatio: currentRatio,
                    isColorEnabled: applyTone
                )

                let finalImage = WatermarkRenderer.render(
                    image: gradedImage,
                    style: frameStyle,
                    metadata: metadata
                )

                let needsReencode = (currentRatio != .full) || applyTone || (frameStyle != .none)
                let finalData = needsReencode
                    ? (finalImage.jpegData(compressionQuality: 0.94) ?? data)
                    : data

                DispatchQueue.main.async {
                    self.lastCapturedImage = finalImage
                    self.lastCapturedMetadata = metadata
                }
                self.savePhotoToLibrary(finalData)
            }
        } else {
            savePhotoToLibrary(data)
        }
    }
}
