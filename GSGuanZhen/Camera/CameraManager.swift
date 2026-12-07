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
    /// 60fps Metal GPU 真 3D LUT 实时取景渲染器
    let metalRenderer = MetalLUTRenderer()

    // MARK: - 主 UI 状态（低频更新，自动持久化至 AppSettingsStore）
    @Published var isFirstFrameReady: Bool = false
    @Published var isAEAFLocked: Bool = false
    @Published var feedback: CompositionFeedback = .initial {
        didSet {
            if isAutoFilmLookEnabled && selectedLUTID == nil {
                if feedback.aestheticDiagnosis.recommendedLUTID != oldValue.aestheticDiagnosis.recommendedLUTID ||
                    feedback.activeMaster.tonePreset != oldValue.activeMaster.tonePreset {
                    syncMetalLook()
                }
            }
        }
    }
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
    @Published var isMasterToneEnabled: Bool = true {
        didSet {
            AppSettingsStore.shared.savedMasterToneEnabled = isMasterToneEnabled
            syncMetalLook()
        }
    }
    /// 可选「AI 自动配片」开关（默认关闭：构图与色彩彻底解耦，保持原片自然；开启后由千类场景模型智能推荐 3D LUT）
    @Published var isAutoFilmLookEnabled: Bool = false {
        didSet {
            AppSettingsStore.shared.savedAutoFilmLookEnabled = isAutoFilmLookEnabled
            syncMetalLook()
        }
    }
    /// 手动选择的 3D LUT ID（nil 表示未指定手工胶片：默认原片自然，或开启 AI 自动配片时智能匹配）
    @Published var selectedLUTID: String? = nil {
        didSet {
            AppSettingsStore.shared.savedLUTID = selectedLUTID
            syncMetalLook()
        }
    }
    @Published var filmOptics: FilmOpticsSettings = .subtle {
        didSet {
            AppSettingsStore.shared.savedFilmOptics = filmOptics
            syncMetalLook()
        }
    }
    @Published var watermarkStyle: WatermarkFrameStyle = .none {
        didSet { AppSettingsStore.shared.savedWatermarkStyle = watermarkStyle }
    }
    @Published var shutterSound: ShutterSoundProfile = .leicaM {
        didSet { AppSettingsStore.shared.savedShutterSound = shutterSound }
    }

    // MARK: - v4.2 / v6.0 五大旗舰拍摄模式 + 横屏零重载 + AI 智拍副驾状态
    @Published var deviceOrientation: CaptureOrientation = .portrait
    @Published var opticalTelemetry: OpticalTelemetry = .neutral
    @Published var copilotRecommendation: AICopilotRecommendation? = nil
    @Published var smartHDRProgressText: String? = nil
    @Published var isAIAutopilotEnabled: Bool = false {
        didSet {
            AppSettingsStore.shared.savedAIAutopilotEnabled = isAIAutopilotEnabled
            stateLock.lock()
            lockedAIAutopilotEnabled = isAIAutopilotEnabled
            stateLock.unlock()
            if !isAIAutopilotEnabled && !isManualExposure && abs(exposureBias) > 0.05 {
                setExposureBias(0.0)
            }
        }
    }
    @Published var shootingMode: ShootingMode = .photo {
        didSet {
            AppSettingsStore.shared.savedShootingMode = shootingMode
            stateLock.lock()
            lockedShootingMode = shootingMode
            stateLock.unlock()
        }
    }
    @Published var aperturePreset: AperturePreset = .f14 {
        didSet { AppSettingsStore.shared.savedAperturePreset = aperturePreset }
    }
    @Published var longExposureStyle: LongExposureStyle = .silkyWater {
        didSet { AppSettingsStore.shared.savedLongExposureStyle = longExposureStyle }
    }
    @Published var longExposureDuration: LongExposureDuration = .twoSec {
        didSet { AppSettingsStore.shared.savedLongExposureDuration = longExposureDuration }
    }
    @Published var burstCount: BurstShotCount = .five {
        didSet { AppSettingsStore.shared.savedBurstCount = burstCount }
    }
    @Published var longExposureProgress: Double = 0.0
    @Published var longExposurePreviewImage: UIImage? = nil
    @Published var burstProgressText: String? = nil
    @Published var lastBurstCandidates: [UIImage] = []

    @Published var flashMode: AVCaptureDevice.FlashMode = .auto
    @Published var aspectRatioMode: AspectRatioMode = .full {
        didSet {
            AppSettingsStore.shared.savedAspectRatio = aspectRatioMode
            stateLock.lock()
            lockedAspectRatioMode = aspectRatioMode
            stateLock.unlock()
        }
    }
    @Published var cameraPosition: AVCaptureDevice.Position = .back {
        didSet { syncMetalLook() }
    }
    @Published var isAIEnabled: Bool = true {
        didSet {
            AppSettingsStore.shared.savedAIEnabled = isAIEnabled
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
    @Published var pendingRenderCount: Int = 0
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
    @Published var isHistogramVisible: Bool = false {
        didSet { AppSettingsStore.shared.savedHistogramVisible = isHistogramVisible }
    }
    @Published var isAutoShutterEnabled: Bool = false {
        didSet {
            AppSettingsStore.shared.savedAutoShutterEnabled = isAutoShutterEnabled
            if !isAutoShutterEnabled {
                optimalHoldStartTime = nil
                DispatchQueue.main.async { self.overlayStore.updateAutoShutterProgress(0) }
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

    // MARK: - 内部管线成员（v4.3 零阻塞双通道：视频流与重型 AI 彻底解耦）
    private let sessionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.session")
    private let videoOutputQueue = DispatchQueue(label: "com.gs.guanzhen.camera.video", qos: .userInteractive)
    private let visionQueue = DispatchQueue(label: "com.gs.guanzhen.camera.vision", qos: .userInitiated)
    private let controlsQueue = DispatchQueue(label: "com.gs.guanzhen.camera.controls")
    private let captureRenderQueue = DispatchQueue(label: "com.gs.guanzhen.capture.render", qos: .userInitiated)
    private let aiBusyLock = NSLock()

    private var videoInput: AVCaptureDeviceInput?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()

    private let visionAnalyzer = VisionAnalyzer()
    private let compositionEngine = CompositionEngine()
    private let motionManager = MotionManager()
    private let smartSuiteDirector = AISmartSuiteDirector()
    private let longExposureEngine = LongExposureEngine()
    private let burstSelectorEngine = BurstSelectorEngine()
    private var hdrBracketImages: [UIImage] = []
    private var hdrExpectedBracketCount: Int = 0
    private var isSingleFrameSmartHDRCapture: Bool = false
    private var cancellables = Set<AnyCancellable>()
    private var hasReceivedFirstFrame = false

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
    private var lockedMetalLUTActive: Bool = false
    private var lockedOverlayPaused: Bool = false
    private var lockedLiveScore: Int = 82
    private var lockedAIAutopilotEnabled: Bool = false
    private var lockedShootingMode: ShootingMode = .photo
    private var lockedExposureBias: Float = 0.0
    private var lockedIsManualExposure: Bool = false

    /// 实时曝光读数缓存（用于 EXIF 与水印）
    private var liveISO: Int = 100
    private var liveShutterLabel: String = "1/120s"
    private var liveApertureLabel: String = "f/1.8"

    var isYOLOLoaded: Bool { visionAnalyzer.isYOLOActive }
    var isDeepLabLoaded: Bool { visionAnalyzer.isDeepLabActive }

    /// 弹窗覆盖取景器（相册/暗房/设置/配方）时暂停后台 AI 推理与 Metal 渲染，零无效功耗发热
    func setOverlayPaused(_ paused: Bool) {
        stateLock.lock()
        lockedOverlayPaused = paused
        stateLock.unlock()
        metalRenderer.setPaused(paused)
        if !paused {
            ThermalPerformanceGovernor.shared.wakeUp()
        }
    }

    var shouldUseMetalLUTOverlay: Bool {
        let resolved = resolvedEffectiveLook()
        return AppSettingsStore.shared.isMetalLUTPreviewEnabled && metalRenderer.isSupported && resolved.isColorActive
    }

    /// 统一解析当前有效胶片色彩（构图与色彩彻底解耦：手工选 LUT > AI 自动配片 > 默认原片自然）
    func resolvedEffectiveLook() -> (lutID: String?, fallbackPreset: MasterTonePreset, isColorActive: Bool) {
        guard isMasterToneEnabled else {
            return (FilmLUTLibrary.naturalID, .natural, false)
        }
        if let id = selectedLUTID {
            let isNatural = (id == FilmLUTLibrary.naturalID)
            return (id, .natural, !isNatural)
        }
        if isAutoFilmLookEnabled {
            let diag = feedback.aestheticDiagnosis
            if diag.topConfidence > 0.25, !diag.recommendedLUTID.isEmpty, FilmLUTLibrary.lut(by: diag.recommendedLUTID) != nil {
                return (diag.recommendedLUTID, feedback.activeMaster.tonePreset, true)
            }
            if let fallbackID = FilmLUTLibrary.lutID(for: feedback.activeMaster.tonePreset) {
                return (fallbackID, feedback.activeMaster.tonePreset, true)
            }
            return (nil, feedback.activeMaster.tonePreset, feedback.activeMaster.tonePreset != .natural)
        }
        return (FilmLUTLibrary.naturalID, .natural, false)
    }

    override init() {
        super.init()
        let settings = AppSettingsStore.shared
        self.aspectRatioMode = settings.savedAspectRatio
        self.selectedLUTID = settings.savedLUTID
        self.isMasterToneEnabled = settings.savedMasterToneEnabled
        self.isAutoFilmLookEnabled = settings.savedAutoFilmLookEnabled
        self.watermarkStyle = settings.savedWatermarkStyle
        self.shutterSound = settings.savedShutterSound
        self.isAIEnabled = settings.savedAIEnabled
        self.isHistogramVisible = settings.savedHistogramVisible
        self.isAutoShutterEnabled = settings.savedAutoShutterEnabled
        self.filmOptics = settings.savedFilmOptics
        self.shootingMode = settings.savedShootingMode
        self.aperturePreset = settings.savedAperturePreset
        self.isAIAutopilotEnabled = settings.savedAIAutopilotEnabled
        self.lockedAIAutopilotEnabled = settings.savedAIAutopilotEnabled
        self.lockedShootingMode = settings.savedShootingMode

        self.motionManager.onOrientationChanged = { [weak self] newOrientation in
            guard let self else { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                self.deviceOrientation = newOrientation
            }
            OrientationController.shared.applyPhysicalOrientation(newOrientation)
        }
        self.longExposureStyle = settings.savedLongExposureStyle
        self.longExposureDuration = settings.savedLongExposureDuration
        self.burstCount = settings.savedBurstCount

        self.visionAnalyzer.updateSensitivity(settings.aiSensitivity)
        self.syncMetalLook()

        settings.$aiSensitivity
            .dropFirst()
            .sink { [weak self] sens in
                self?.visionQueue.async {
                    self?.visionAnalyzer.updateSensitivity(sens)
                }
            }
            .store(in: &cancellables)

        settings.$isMetalLUTPreviewEnabled
            .dropFirst()
            .sink { [weak self] _ in
                self?.syncMetalLook()
            }
            .store(in: &cancellables)

        settings.$mirrorFrontCamera
            .dropFirst()
            .sink { [weak self] _ in
                self?.syncMetalLook()
            }
            .store(in: &cancellables)

        // 异步恢复胶卷最新缩略图（零阻塞启动）
        FilmRollStore.shared.$items
            .receive(on: DispatchQueue.main)
            .sink { [weak self] items in
                guard let self, self.lastCapturedImage == nil, let first = items.first else { return }
                DispatchQueue.global(qos: .utility).async {
                    if let img = FilmRollStore.shared.image(for: first) {
                        DispatchQueue.main.async {
                            if self.lastCapturedImage == nil {
                                self.lastCapturedImage = img
                                self.lastCapturedMetadata = first.toCapturedMetadata
                            }
                        }
                    }
                }
            }
            .store(in: &cancellables)
    }

    private func syncMetalLook() {
        let settings = AppSettingsStore.shared
        let resolved = resolvedEffectiveLook()
        let active = settings.isMetalLUTPreviewEnabled && metalRenderer.isSupported && resolved.isColorActive
        stateLock.lock()
        lockedMetalLUTActive = active
        stateLock.unlock()

        metalRenderer.updateLook(
            lutID: resolved.lutID,
            fallbackPreset: resolved.fallbackPreset,
            optics: filmOptics,
            isEnabled: resolved.isColorActive,
            isMirroredFront: cameraPosition == .front && settings.mirrorFrontCamera
        )
    }

    // MARK: - 生命周期

    func start() {
        hasReceivedFirstFrame = false
        checkPermissionAndConfigure()
        motionManager.start()
    }

    func stop() {
        cancelTimerCountdown()
        longExposureEngine.cancel()
        burstSelectorEngine.cancel()
        motionManager.stop()
        DispatchQueue.main.async {
            self.isFirstFrameReady = false
            self.longExposureProgress = 0
            self.longExposurePreviewImage = nil
            self.burstProgressText = nil
        }
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    var activeLUTDisplayName: String {
        let resolved = resolvedEffectiveLook()
        if resolved.isColorActive, let id = resolved.lutID, let lut = FilmLUTLibrary.lut(by: id) {
            return lut.localizedName
        }
        return LocalizationManager.shared.t("原片自然", en: "Natural", ja: "ナチュラル")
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
            videoOutput.setSampleBufferDelegate(self, queue: videoOutputQueue)
            if session.canAddOutput(videoOutput) {
                session.addOutput(videoOutput)
            }
        }

        if !session.outputs.contains(photoOutput) {
            if session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
                photoOutput.maxPhotoQualityPrioritization = .quality
                if #available(iOS 17.0, *) {
                    if photoOutput.isZeroShutterLagSupported {
                        photoOutput.isZeroShutterLagEnabled = true
                    }
                    if photoOutput.isResponsiveCaptureSupported {
                        photoOutput.isResponsiveCaptureEnabled = true
                    }
                    if photoOutput.isFastCapturePrioritizationSupported {
                        photoOutput.isFastCapturePrioritizationEnabled = true
                    }
                }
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

        // 3. 轻按两下切换 2：6 大拍摄风格分块滚轮（AI 自动 / 风景 / 人像 / 街拍 / 建筑与夜景 / 静物与美食 / 生态与萌宠）
        let styleTitles = [
            LocalizationManager.shared.t("AI 自动", en: "AI Auto", ja: "AI 自動")
        ] + MasterSubjectDomain.allCases.map(\.localizedTitle)
        let stylePicker = AVCaptureIndexPicker(
            LocalizationManager.shared.t("拍摄风格", en: "Shooting Style", ja: "撮影スタイル"),
            symbolName: "square.grid.2x2",
            localizedIndexTitles: styleTitles
        )
        stylePicker.setActionQueue(DispatchQueue.main) { [weak self] index in
            guard let self else { return }
            if index == 0 {
                self.selectMaster(nil)
            } else if index - 1 < MasterSubjectDomain.allCases.count {
                let domain = MasterSubjectDomain.allCases[index - 1]
                if let firstTemplate = MasterPhotographyLibrary.masters(in: domain).first {
                    self.selectMaster(firstTemplate)
                }
            }
            AcousticHapticEngine.shared.playDialTick()
        }

        // 4. 轻按两下切换 3：48 套电影 3D LUT 色彩滚轮（原片自然 / AI 自动配片 / 全系列胶片）
        let lutNames = [
            LocalizationManager.shared.t("原片自然", en: "Natural", ja: "ナチュラル"),
            LocalizationManager.shared.t("AI 自动配片", en: "AI Auto Film", ja: "AI 自動配片")
        ] + FilmLUTLibrary.allLUTs.map(\.localizedName)
        let lutPicker = AVCaptureIndexPicker(
            LocalizationManager.shared.t("电影胶片", en: "Film LUT", ja: "シネマLUT"),
            symbolName: "camera.filters",
            localizedIndexTitles: lutNames
        )
        lutPicker.setActionQueue(DispatchQueue.main) { [weak self] index in
            guard let self else { return }
            if index == 0 {
                self.selectedLUTID = nil
                self.isAutoFilmLookEnabled = false
            } else if index == 1 {
                self.selectedLUTID = nil
                self.isAutoFilmLookEnabled = true
                self.isMasterToneEnabled = true
            } else if index - 2 < FilmLUTLibrary.allLUTs.count {
                self.selectedLUTID = FilmLUTLibrary.allLUTs[index - 2].id
                self.isAutoFilmLookEnabled = false
                self.isMasterToneEnabled = true
            }
            AcousticHapticEngine.shared.playDialTick()
        }

        let controls: [AVCaptureControl] = [zoomSlider, evSlider, stylePicker, lutPicker]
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

    // MARK: - 交互控制（分块拍摄模板、配方、变焦、对焦锁目标、手动 M 档）

    func selectMaster(_ master: MasterStyle?, syncRecommendedParams: Bool? = nil) {
        if let master {
            masterSelection = .manual(master)
            preferredRule = master.baseRule
            AppSettingsStore.shared.recordRecentTemplate(master.id)

            let shouldSync = syncRecommendedParams ?? AppSettingsStore.shared.syncTemplateParameters
            if shouldSync {
                aspectRatioMode = master.preferredAspectRatio
                shootingMode = master.recommendedMode
                if let ap = master.recommendedAperture {
                    aperturePreset = ap
                }
                if let le = master.recommendedLongExposureStyle {
                    longExposureStyle = le
                }
                if let lutID = master.recommendedLUTID {
                    selectedLUTID = lutID
                    isAutoFilmLookEnabled = false
                    isMasterToneEnabled = true
                }
                let clampedZoom = max(minDisplayZoomFactor, min(maxDisplayZoomFactor, master.recommendedZoom))
                if abs(clampedZoom - displayZoomFactor) > 0.08 {
                    setZoom(displayFactor: clampedZoom, ramp: true)
                }
            }
            AcousticHapticEngine.shared.playFocusLock()
            showToast(LocalizationManager.shared.t(
                "已启用「\(master.localizedName)」模板指引",
                en: "Template active: \(master.localizedName)",
                ja: "テンプレート適用：\(master.localizedName)"
            ))
        } else {
            masterSelection = .auto
            preferredRule = .auto
            AcousticHapticEngine.shared.playDialTick()
            showToast(LocalizationManager.shared.t(
                "已切回 AI 全自动场景识别",
                en: "Switched to AI Auto Scene",
                ja: "AI 自動認識に切替"
            ))
        }
    }

    /// 一键套用完整摄影配方（Recipe）——构图始终保持 GS 全域美学自动引擎，仅应用胶片 LUT 与光学参数
    func applyRecipe(_ recipe: PhotographyRecipe) {
        masterSelection = .auto
        selectedLUTID = recipe.lutID
        isAutoFilmLookEnabled = false
        isMasterToneEnabled = true
        filmOptics = recipe.optics
        aspectRatioMode = recipe.aspectRatio
        watermarkStyle = recipe.watermarkStyle
        AcousticHapticEngine.shared.playFocusLock()
        showToast(LocalizationManager.shared.t("已载入配方：\(recipe.name)", en: "Recipe loaded: \(recipe.name)", ja: "レシピ適用：\(recipe.name)"))
    }

    func switchCamera() {
        let nextPosition: AVCaptureDevice.Position = (cameraPosition == .back) ? .front : .back
        visionQueue.async { [weak self] in
            self?.visionAnalyzer.handleZoomTransition()
        }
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
        let previousZoom = displayZoomFactor
        let zoomRatioDelta = abs(displayFactor - previousZoom) / max(0.5, previousZoom)
        if zoomRatioDelta >= 0.24 {
            // 跨物理镜头（0.5× / 1× / 2× / 3×）或大幅变焦瞬间触发防飞框保护
            visionQueue.async { [weak self] in
                self?.visionAnalyzer.handleZoomTransition()
            }
        }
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

    /// 单击取景画面：纯粹硬件对焦与测光（不破坏现有 AI 锁定状态，也不会误锁空气）
    func focusOnly(at devicePoint: CGPoint) {
        AcousticHapticEngine.shared.playFocusLock()
        DispatchQueue.main.async {
            self.isAEAFLocked = false
        }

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
    }

    /// 双击取景画面任意物体：精准死锁 AI 构图指引点（首帧自动调用 iOS 17+ 前景抠图贴合真实轮廓）
    func lockAITarget(at devicePoint: CGPoint, normalizedPortraitPoint: CGPoint) {
        AcousticHapticEngine.shared.playOptimalCue()
        guard isAIEnabled else { return }
        let visibleRect = overlayStore.visibleSensorRect
        visionQueue.async { [weak self] in
            guard let self else { return }
            let lockedName = self.visionAnalyzer.lockObject(
                atScreenPoint: normalizedPortraitPoint,
                visibleSensorRect: visibleRect
            )
            DispatchQueue.main.async {
                self.overlayStore.updateLockState(isLocked: lockedName != nil, label: lockedName)
            }
        }
    }

    /// 长按取景画面 0.45s：纯硬件级 AE/AF 双锁定（对焦与曝光同时锁定，不干扰 AI 锁点）
    func lockAEAF(at devicePoint: CGPoint) {
        AcousticHapticEngine.shared.playFocusLock()
        DispatchQueue.main.async {
            self.isAEAFLocked = true
        }

        sessionQueue.async { [weak self] in
            guard let self, let device = self.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = devicePoint
                }
                if device.isFocusModeSupported(.autoFocus) {
                    device.focusMode = .autoFocus
                } else if device.isFocusModeSupported(.locked) {
                    device.focusMode = .locked
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                }
                if device.isExposureModeSupported(.locked) {
                    device.exposureMode = .locked
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func unlockAEAF() {
        DispatchQueue.main.async {
            self.isAEAFLocked = false
        }
        sessionQueue.async { [weak self] in
            guard let device = self?.videoInput?.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {}
        }
        AcousticHapticEngine.shared.playDialTick()
    }

    func unlockTrackedTarget() {
        visionQueue.async { [weak self] in
            self?.visionAnalyzer.unlockObject()
            self?.compositionEngine.reset()
        }
        DispatchQueue.main.async {
            self.overlayStore.updateLockState(isLocked: false, label: nil)
        }
        AcousticHapticEngine.shared.playDialTick()
    }

    // MARK: - AI 智拍副驾一键采纳与关闭

    func applyCopilotRecommendation(_ rec: AICopilotRecommendation) {
        ThermalPerformanceGovernor.shared.wakeUp()
        AcousticHapticEngine.shared.playOptimalCue()
        smartSuiteDirector.markHandled(rec.id)
        withAnimation(.easeOut(duration: 0.18)) {
            copilotRecommendation = nil
        }

        switch rec.action {
        case .switchMode(let mode):
            withAnimation(.easeInOut(duration: 0.18)) {
                shootingMode = mode
            }
            showToast(LocalizationManager.shared.t("AI 副驾已切至 \(mode.localizedTitle)", en: "Copilot → \(mode.localizedTitle)", ja: "Copilot → \(mode.localizedTitle)"))
        case .setZoom(let factor):
            setZoom(displayFactor: factor, ramp: true)
            showToast(LocalizationManager.shared.t("AI 副驾已切至 \(String(format: "%.1f", factor))× 焦段", en: "Copilot → \(String(format: "%.1f", factor))×", ja: "Copilot → \(String(format: "%.1f", factor))×"))
        case .adjustEV(let ev):
            setExposureBias(ev)
            showToast(LocalizationManager.shared.t(String(format: "AI 副驾已调整曝光 %+.1fEV", ev), en: String(format: "Copilot EV %+.1f", ev), ja: String(format: "Copilot EV %+.1f", ev)))
        case .switchAspectRatio(let ratio):
            withAnimation(.easeInOut(duration: 0.2)) {
                aspectRatioMode = ratio
            }
            showToast(LocalizationManager.shared.t("AI 副驾已切至 \(ratio.rawValue) 电影画幅", en: "Copilot → \(ratio.rawValue)", ja: "Copilot → \(ratio.rawValue)"))
        case .stabilizeHint:
            break
        }
    }

    func dismissCopilotRecommendation() {
        if let rec = copilotRecommendation {
            smartSuiteDirector.markHandled(rec.id)
        }
        withAnimation(.easeOut(duration: 0.16)) {
            copilotRecommendation = nil
        }
    }

    // MARK: - PRO 专业手动 M 档控制（EV / ISO / 快门 / 手动对焦 MF / 色温 WB）

    func setExposureBias(_ bias: Float) {
        let clamped = max(-2.0, min(2.0, bias))
        exposureBias = clamped
        stateLock.lock()
        lockedExposureBias = clamped
        lockedIsManualExposure = false
        stateLock.unlock()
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
        stateLock.lock()
        lockedIsManualExposure = true
        stateLock.unlock()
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

        // 分发至五大旗舰拍摄模式：慢门 / AI 连拍 / 智能 HDR 包围融合 / 大光圈 / 经典照片
        switch shootingMode {
        case .longExposure:
            startLongExposureCapture()
            return
        case .burst:
            startAIBurstCapture()
            return
        case .smartHDR:
            captureSmartHDRBracket()
            return
        case .photo, .aperture:
            break
        }

        let captureOrientation: CaptureOrientation
        if OrientationController.shared.isOrientationLocked {
            switch OrientationController.shared.activeInterfaceOrientation {
            case .landscapeRight: captureOrientation = .landscapeLeft
            case .landscapeLeft: captureOrientation = .landscapeRight
            default: captureOrientation = .portrait
            }
        } else {
            captureOrientation = motionManager.latestOrientation
        }

        DispatchQueue.main.async {
            self.isCapturing = true
            self.onShutterFired?()
            AcousticHapticEngine.shared.playShutter(profile: self.shutterSound)
        }

        let currentFlash = flashMode
        let want48MP = isHighRes48MPEnabled && DeviceCapabilityManager.shared.supports48MP
        let wantProRAW = isProRAWEnabled && DeviceCapabilityManager.shared.supportsProRAW
        let formatPref = AppSettingsStore.shared.captureFormat
        let mirrorFront = AppSettingsStore.shared.mirrorFrontCamera

        sessionQueue.async { [weak self] in
            guard let self else { return }

            self.isSingleFrameSmartHDRCapture = false
            self.hdrExpectedBracketCount = 0
            self.hdrBracketImages.removeAll(keepingCapacity: true)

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
            } else if formatPref == .heif && self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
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
            settings.photoQualityPrioritization = (want48MP || wantProRAW) ? .quality : .balanced

            self.applyCaptureOrientation(captureOrientation, mirrorFront: mirrorFront)

            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    /// 将当前 60Hz 重力传感物理方向精确写入拍照连接，保证横屏成片 100% 为真横屏 EXIF 与像素矩阵
    private func applyCaptureOrientation(_ captureOrientation: CaptureOrientation, mirrorFront: Bool) {
        guard let connection = self.photoOutput.connection(with: .video) else { return }
        let isFront = (self.cameraPosition == .front)
        if #available(iOS 17.0, *) {
            let angle = captureOrientation.videoRotationAngle(isFrontCamera: isFront)
            if connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
        } else if connection.isVideoOrientationSupported {
            connection.videoOrientation = captureOrientation.avVideoOrientation
        }
        if isFront && connection.isVideoMirroringSupported {
            connection.isVideoMirrored = mirrorFront
        }
    }

    /// 第 5 大旗舰模式：智能 HDR 三帧包围曝光采集（-1.5EV / 0EV / +1.5EV），硬件不支持时自动单帧 HDR 兜底
    private func captureSmartHDRBracket() {
        let captureOrientation: CaptureOrientation
        if OrientationController.shared.isOrientationLocked {
            switch OrientationController.shared.activeInterfaceOrientation {
            case .landscapeRight: captureOrientation = .landscapeLeft
            case .landscapeLeft: captureOrientation = .landscapeRight
            default: captureOrientation = .portrait
            }
        } else {
            captureOrientation = motionManager.latestOrientation
        }
        let mirrorFront = AppSettingsStore.shared.mirrorFrontCamera

        DispatchQueue.main.async {
            self.isCapturing = true
            self.smartHDRProgressText = "HDR 1 / 3"
            self.onShutterFired?()
            AcousticHapticEngine.shared.playShutter(profile: self.shutterSound)
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if let dev = self.videoInput?.device {
                self.liveISO = Int(dev.iso.rounded())
                let sec = CMTimeGetSeconds(dev.exposureDuration)
                self.liveShutterLabel = (sec > 0 && sec < 0.5)
                    ? "1/\(max(1, Int((1.0 / sec).rounded())))s"
                    : String(format: "%.1fs", max(0.1, sec))
                self.liveApertureLabel = String(format: "f/%.1f", dev.lensAperture)
            }

            self.applyCaptureOrientation(captureOrientation, mirrorFront: mirrorFront)
            self.hdrBracketImages.removeAll(keepingCapacity: true)

            if self.photoOutput.maxBracketedCapturePhotoCount >= 3 {
                let evBiases: [Float] = [-1.5, 0.0, 1.5]
                let bracketedSettings = evBiases.map {
                    AVCaptureAutoExposureBracketedStillImageSettings.autoExposureSettings(exposureTargetBias: $0)
                }
                let bracket = AVCapturePhotoBracketSettings(
                    rawPixelFormatType: 0,
                    processedFormat: [AVVideoCodecKey: AVVideoCodecType.jpeg],
                    bracketedSettings: bracketedSettings
                )
                self.hdrExpectedBracketCount = 3
                self.isSingleFrameSmartHDRCapture = false
                self.photoOutput.capturePhoto(with: bracket, delegate: self)
            } else {
                // 镜头不支持硬件包围曝光时自动优雅降级至单帧局部色调映射 HDR
                self.hdrExpectedBracketCount = 0
                self.isSingleFrameSmartHDRCapture = true
                DispatchQueue.main.async {
                    self.smartHDRProgressText = "HDR"
                }
                let fallback = AVCapturePhotoSettings()
                self.photoOutput.capturePhoto(with: fallback, delegate: self)
            }
        }
    }

    // MARK: - 手持流光慢门与 AI 优选连拍控制

    private func startLongExposureCapture() {
        let style = longExposureStyle
        let duration = longExposureDuration
        let mirrorFront = cameraPosition == .front && AppSettingsStore.shared.mirrorFrontCamera

        DispatchQueue.main.async {
            self.isCapturing = true
            self.longExposureProgress = 0.02
            self.longExposurePreviewImage = nil
            AcousticHapticEngine.shared.playShutter(profile: self.shutterSound)
        }

        longExposureEngine.start(
            style: style,
            duration: duration,
            mirrorHorizontally: mirrorFront,
            onProgress: { [weak self] progress, preview in
                guard let self else { return }
                self.longExposureProgress = progress
                if let preview {
                    self.longExposurePreviewImage = preview
                }
            },
            onComplete: { [weak self] resultImage in
                guard let self else { return }
                self.isCapturing = false
                self.longExposureProgress = 0
                self.longExposurePreviewImage = nil
                AcousticHapticEngine.shared.playFocusLock()

                guard let rawImage = resultImage else {
                    self.showToast(LocalizationManager.shared.t("慢门合成取消", en: "Long exposure canceled", ja: "スローシャッター中止"))
                    return
                }
                let loc = LocalizationManager.shared
                let toast = loc.t(
                    "慢门 \(duration.label) · \(style.localizedName) 已保存",
                    en: "Slow \(duration.label) · \(style.localizedName) Saved",
                    ja: "スロー \(duration.label) 保存完了"
                )
                self.finalizeCapturedImage(
                    rawImage,
                    rawData: nil,
                    modeOverride: .longExposure,
                    apertureOverride: nil,
                    shutterOverride: duration.label,
                    customToast: toast
                )
            }
        )
    }

    private func startAIBurstCapture() {
        let count = burstCount
        let mirrorFront = cameraPosition == .front && AppSettingsStore.shared.mirrorFrontCamera

        DispatchQueue.main.async {
            self.isCapturing = true
            self.burstProgressText = "1 / \(count.rawValue)"
            self.onShutterFired?()
            AcousticHapticEngine.shared.playShutter(profile: self.shutterSound)
        }

        burstSelectorEngine.start(
            count: count,
            mirrorHorizontally: mirrorFront,
            onProgress: { [weak self] current, total in
                guard let self else { return }
                self.burstProgressText = "\(current) / \(total)"
                AcousticHapticEngine.shared.playDialTick()
            },
            onComplete: { [weak self] best, allImages in
                guard let self else { return }
                self.isCapturing = false
                self.burstProgressText = nil
                self.lastBurstCandidates = allImages

                guard let best else {
                    self.showToast(LocalizationManager.shared.t("连拍失败，请重试", en: "Burst capture failed", ja: "連写に失敗しました"))
                    return
                }
                let loc = LocalizationManager.shared
                let toast = loc.t(
                    "AI 已从 \(count.rawValue) 张连拍中优选最佳（\(best.totalScore)分）",
                    en: "AI picked Best Shot of \(count.rawValue) (\(best.totalScore) pts)",
                    ja: "\(count.rawValue) 枚からベストショット選出（\(best.totalScore)点）"
                )
                self.finalizeCapturedImage(
                    best.image,
                    rawData: nil,
                    modeOverride: .burst,
                    apertureOverride: nil,
                    shutterOverride: nil,
                    scoreOverride: best.totalScore,
                    customToast: toast
                )
            }
        )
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
        let metalActive = lockedMetalLUTActive
        let overlayPaused = lockedOverlayPaused
        let currentLiveScore = lockedLiveScore
        stateLock.unlock()

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // 首帧到达即刻通知 UI 揭幕，零黑屏卡顿
        if !hasReceivedFirstFrame {
            hasReceivedFirstFrame = true
            DispatchQueue.main.async { [weak self] in
                self?.isFirstFrameReady = true
            }
        }

        // 弹窗覆盖取景器期间立即跳过实时 AI 与 Metal 滤镜渲染，零后台发热耗电
        if overlayPaused {
            return
        }

        let now = CACurrentMediaTime()
        let ifaceOrient = overlayStore.interfaceOrientation
        let isFront = (currentCameraPositionForVision == .front)
        let orientation: CGImagePropertyOrientation
        switch ifaceOrient {
        case .landscapeRight:
            orientation = isFront ? .upMirrored : .up
        case .landscapeLeft:
            orientation = isFront ? .downMirrored : .down
        default:
            orientation = isFront ? .leftMirrored : .right
        }

        // 0a. Metal 60fps 实时真 3D LUT 所见即所得取景渲染（全向支持竖屏/左横屏/右横屏；原片态零 GPU 渲染开销）
        if metalActive && !longExposureEngine.isActive {
            metalRenderer.enqueueFrame(
                pixelBuffer: pixelBuffer,
                isFrontCamera: isFront,
                interfaceOrientation: ifaceOrient
            )
        }

        // 0b. 手持流光慢门与 AI 优选连拍帧采集（自动按当前物理横竖屏输出真方向成片）
        if longExposureEngine.isActive {
            let streamOrientation = motionManager.latestOrientation.cgImageOrientation(isFrontCamera: currentCameraPositionForVision == .front)
            longExposureEngine.processFrame(pixelBuffer: pixelBuffer, orientation: streamOrientation)
            return
        }
        if burstSelectorEngine.isActive {
            let streamOrientation = motionManager.latestOrientation.cgImageOrientation(isFrontCamera: currentCameraPositionForVision == .front)
            burstSelectorEngine.processFrame(
                pixelBuffer: pixelBuffer,
                orientation: streamOrientation,
                liveCompositionScore: currentLiveScore
            )
            return
        }

        // 1. 零阻塞异步 AI 调度门控：由冰芯温控中枢动态调节高频步进间隔，绝不卡死取景器！
        let policy = ThermalPerformanceGovernor.shared.currentPolicySnapshot
        let needProAssist = (wantPeaking || wantZebra) && (now - lastProAssistTime >= 0.10)
        guard aiActive || needProAssist else { return }

        aiBusyLock.lock()
        let canDispatchAI = !isAnalyzingFrame && ((now - lastFrameProcessTime) >= policy.trackingInterval || needProAssist)
        if canDispatchAI {
            isAnalyzingFrame = true
            if aiActive && (now - lastFrameProcessTime) >= policy.trackingInterval {
                lastFrameProcessTime = now
            }
            if needProAssist {
                lastProAssistTime = now
            }
        }
        aiBusyLock.unlock()

        guard canDispatchAI else { return }

        let visibleSensorRect = overlayStore.visibleSensorRect
        let previewSize = overlayStore.previewBoundsSize
        let activeFrameRect = TrackingOverlayStore.activeFrameRect(for: ratioMode, screenSize: previewSize)
        let motionSnapshot = motionManager.latestSnapshot

        visionQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.aiBusyLock.lock()
                self.isAnalyzingFrame = false
                self.aiBusyLock.unlock()
            }

            // PRO 模式实时对焦峰值 & 过曝斑马纹（在后台 AI 队列轻量渲染，不拖慢视频流）
            if needProAssist {
                let assistImg = self.visionAnalyzer.lightAnalyzer.renderProAssistOverlay(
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

            let visionResult = self.visionAnalyzer.analyze(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                visibleSensorRect: visibleSensorRect,
                motion: motionSnapshot,
                zoomFactor: currentZoom
            )

            let result = self.compositionEngine.evaluate(
                vision: visionResult,
                horizon: motionSnapshot.horizon,
                preferredRule: rule,
                masterSelection: masterMode,
                activeFrameRect: activeFrameRect
            )

            self.stateLock.lock()
            self.lockedLiveScore = result.score
            self.stateLock.unlock()

            let publishTime = CACurrentMediaTime()
            let shouldPublishHUD = (publishTime - self.lastHUDPublishTime) >= 0.16
            if shouldPublishHUD {
                self.lastHUDPublishTime = publishTime
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }

                // 计算自动快门充能进度并与 17 个几何属性一并单次原子提交
                var nextAutoProgress: Double? = nil
                var shouldFireAutoShutter = false
                if self.isAutoShutterEnabled && !self.isCapturing && self.timerCountdownRemaining == 0 {
                    let t = CACurrentMediaTime()
                    if result.isOptimal && result.horizon.isLevel && (t - self.lastAutoShutterTime > 2.8) {
                        if self.optimalHoldStartTime == nil {
                            self.optimalHoldStartTime = t
                        }
                        let held = t - (self.optimalHoldStartTime ?? t)
                        if held >= 0.60 {
                            self.optimalHoldStartTime = nil
                            self.lastAutoShutterTime = t
                            nextAutoProgress = 0.0
                            shouldFireAutoShutter = true
                        } else {
                            nextAutoProgress = min(1.0, held / 0.60)
                        }
                    } else {
                        self.optimalHoldStartTime = nil
                        if self.overlayStore.autoShutterProgress > 0 {
                            nextAutoProgress = 0.0
                        }
                    }
                }

                self.overlayStore.applyFrameUpdate(
                    result: result,
                    yoloCandidates: visionResult.yoloObjects,
                    autoShutterProgress: nextAutoProgress
                )

                if shouldPublishHUD {
                    self.feedback = result

                    // 实时光学遥测 HUD（焦距 / ISO / 快门 / EV / 高光阴影预警 / 安全快门防抖）
                    let focalMM = Int((24.0 * self.displayZoomFactor).rounded())
                    var curISO = self.liveISO
                    var curSec = self.manualShutterSeconds
                    var curShutterText = self.liveShutterLabel
                    var curApertureText = self.liveApertureLabel
                    if let dev = self.videoInput?.device {
                        curISO = Int(dev.iso.rounded())
                        curSec = max(0.0001, CMTimeGetSeconds(dev.exposureDuration))
                        curShutterText = (curSec < 0.5)
                            ? "1/\(max(1, Int((1.0 / curSec).rounded())))s"
                            : String(format: "%.1fs", curSec)
                        curApertureText = String(format: "f/%.1f", dev.lensAperture)
                    }
                    let safeShutterLimit = 1.0 / max(24.0, Double(focalMM) * 1.35)
                    let shakeWarn = (curSec > safeShutterLimit) && (motionSnapshot.handShakeRate > 0.22)

                    let telemetry = OpticalTelemetry(
                        equivalentFocalMM: focalMM,
                        iso: curISO,
                        shutterSeconds: curSec,
                        shutterLabel: curShutterText,
                        apertureLabel: curApertureText,
                        exposureBias: self.exposureBias,
                        highlightClipRatio: result.lighting.overexposedRatio,
                        shadowCrushRatio: result.lighting.underexposedRatio,
                        handShakeRate: motionSnapshot.handShakeRate,
                        isShakeWarning: shakeWarn
                    )
                    self.opticalTelemetry = telemetry

                    // AI 智拍副驾导演建议 + AI 全托管自动高光保护 EV 守护
                    let rec = self.smartSuiteDirector.evaluate(
                        feedback: result,
                        telemetry: telemetry,
                        shootingMode: self.shootingMode,
                        aspectRatio: self.aspectRatioMode,
                        displayZoom: self.displayZoomFactor,
                        maxZoom: self.maxDisplayZoomFactor,
                        isManualExposure: self.isManualExposure,
                        isAutopilotEnabled: self.isAIAutopilotEnabled,
                        now: publishTime
                    )
                    if rec != self.copilotRecommendation {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            self.copilotRecommendation = rec
                        }
                    }

                    if let autoEV = self.smartSuiteDirector.computeAutopilotEVTarget(
                        lighting: result.lighting,
                        currentEV: self.exposureBias,
                        isManualExposure: self.isManualExposure,
                        isAutopilotEnabled: self.isAIAutopilotEnabled,
                        now: publishTime
                    ) {
                        self.setExposureBias(autoEV)
                    }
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

                if shouldFireAutoShutter {
                    self.capturePhotoImmediate()
                }
            }
        }
    }
}

// MARK: - 拍照回调代理（3D LUT + 胶片光学 + 6 画幅 + 4 款高定水印相框 + AI 复盘元数据）

extension CameraManager: AVCapturePhotoCaptureDelegate {
    /// 硬件曝光完成瞬间立刻解锁快门（单拍与大光圈支持随按随拍零等待，后处理无缝入后台队列）
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings
    ) {
        if hdrExpectedBracketCount == 0 {
            DispatchQueue.main.async { [weak self] in
                self?.isCapturing = false
            }
        }
    }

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

        // 智能 HDR 三帧包围曝光收集与 GPU 融合
        if hdrExpectedBracketCount > 0 {
            if let data = photo.fileDataRepresentation(), let img = UIImage(data: data) {
                hdrBracketImages.append(img)
            }
            let count = hdrBracketImages.count
            let expected = hdrExpectedBracketCount
            if count < expected {
                DispatchQueue.main.async {
                    self.smartHDRProgressText = "HDR \(count + 1) / \(expected)"
                }
                return
            }

            let frames = hdrBracketImages
            hdrBracketImages.removeAll(keepingCapacity: true)
            hdrExpectedBracketCount = 0

            DispatchQueue.main.async {
                self.smartHDRProgressText = LocalizationManager.shared.t("HDR 融合中...", en: "Fusing HDR...", ja: "HDR 合成中...")
            }

            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                let fused: UIImage
                if frames.count >= 3 {
                    fused = SmartHDREngine.fuseBracketImages(
                        underExposed: frames[0],
                        normalExposed: frames[1],
                        overExposed: frames[2]
                    )
                } else if let first = frames.first {
                    fused = SmartHDREngine.enhanceSingleFrameHDR(first)
                } else {
                    DispatchQueue.main.async {
                        self.isCapturing = false
                        self.smartHDRProgressText = nil
                    }
                    return
                }

                DispatchQueue.main.async {
                    self.isCapturing = false
                    self.smartHDRProgressText = nil
                }
                let toast = LocalizationManager.shared.t("智能 HDR 三帧融合已保存", en: "Smart HDR Saved", ja: "スマートHDR 保存完了")
                self.finalizeCapturedImage(
                    fused,
                    rawData: nil,
                    modeOverride: .smartHDR,
                    apertureOverride: nil,
                    shutterOverride: "HDR 3×",
                    scoreOverride: nil,
                    customToast: toast
                )
            }
            return
        }

        DispatchQueue.main.async {
            self.isCapturing = false
            self.smartHDRProgressText = nil
        }

        guard error == nil, let data = photo.fileDataRepresentation() else {
            isSingleFrameSmartHDRCapture = false
            showToast(LocalizationManager.shared.t("拍摄失败，请重试", en: "Capture failed", ja: "撮影に失敗しました"))
            return
        }

        if let rawImage = UIImage(data: data) {
            if isSingleFrameSmartHDRCapture {
                isSingleFrameSmartHDRCapture = false
                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    guard let self else { return }
                    let enhanced = SmartHDREngine.enhanceSingleFrameHDR(rawImage)
                    let toast = LocalizationManager.shared.t("智能 HDR 已保存", en: "Smart HDR Saved", ja: "スマートHDR 保存完了")
                    self.finalizeCapturedImage(
                        enhanced,
                        rawData: nil,
                        modeOverride: .smartHDR,
                        apertureOverride: nil,
                        shutterOverride: "HDR",
                        scoreOverride: nil,
                        customToast: toast
                    )
                }
                return
            }

            let appliedAperture: AperturePreset? = (shootingMode == .aperture) ? aperturePreset : nil
            finalizeCapturedImage(
                rawImage,
                rawData: data,
                modeOverride: shootingMode,
                apertureOverride: appliedAperture,
                shutterOverride: nil,
                scoreOverride: nil,
                customToast: nil
            )
        } else {
            savePhotoToLibrary(data)
        }
    }

    /// 统一成片后处理与存储管线（v7.0 非阻塞后台队列）：
    /// DepthAnythingV2 真渐变大光圈 -> 16-bit Display P3 65³ 3D LUT / 肤色保护 / 暗部降噪 / 光学影调 -> 高定水印 -> 广色域 EXIF HEIF/JPEG 落盘 -> 观帧无损胶卷
    private func finalizeCapturedImage(
        _ rawImage: UIImage,
        rawData: Data?,
        modeOverride: ShootingMode,
        apertureOverride: AperturePreset?,
        shutterOverride: String?,
        scoreOverride: Int? = nil,
        customToast: String? = nil
    ) {
        let currentRatio = aspectRatioMode
        let resolvedLook = resolvedEffectiveLook()
        let applyTone = resolvedLook.isColorActive
        let activeMaster = feedback.activeMaster
        let lutID = resolvedLook.lutID
        let fallbackPreset = resolvedLook.fallbackPreset
        let optics = filmOptics
        let frameStyle = watermarkStyle
        let score = scoreOverride ?? feedback.score
        let critique = feedback.portraitPose.cueText ?? activeMaster.shootingTip
        let focalMM = Int((24.0 * displayZoomFactor).rounded())
        let capturedISO = liveISO
        let saveOriginalToPhotos = AppSettingsStore.shared.saveOriginalCopy
        let captureFormat = AppSettingsStore.shared.captureFormat
        let renderingProfile = AppSettingsStore.shared.opticalRenderingProfile
        let skinProtect = AppSettingsStore.shared.isSkinToneProtectionEnabled
        let apertureText = apertureOverride?.rawValue ?? liveApertureLabel
        let shutterText = shutterOverride ?? liveShutterLabel

        let metadata = CapturedPhotoMetadata(
            deviceName: DeviceCapabilityManager.shared.watermarkDeviceName,
            focalLengthMM: focalMM,
            aperture: apertureText,
            shutterSpeed: shutterText,
            iso: capturedISO,
            masterName: activeMaster.name,
            lutName: activeLUTDisplayName,
            compositionScore: score,
            masterCritique: critique,
            aspectRatio: currentRatio,
            timestamp: Date()
        )

        DispatchQueue.main.async {
            self.pendingRenderCount += 1
        }

        captureRenderQueue.async { [weak self] in
            guard let self else { return }
            defer {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.pendingRenderCount = max(0, self.pendingRenderCount - 1)
                }
            }

            // 1. 若处于大光圈散景模式，施加 DepthAnythingV2 连续景深 + 圆形高光光斑 + 发丝防溢色
            var workingImage = rawImage
            if let aperture = apertureOverride {
                workingImage = ApertureBokehEngine.applyOpticalBokeh(to: workingImage, aperture: aperture)
            }

            // 2. 16-bit Display P3 影院级管线：高 ISO 暗部降噪 + 65³ 3D LUT + 人像肤色保护 + 光学影调 + 颗粒/光晕/暗角 + 6 画幅
            let gradedImage = MasterToneProcessor.processCapturedImage(
                workingImage,
                lutID: lutID,
                fallbackPreset: fallbackPreset,
                optics: optics,
                aspectRatio: currentRatio,
                isColorEnabled: applyTone,
                renderingProfile: renderingProfile,
                skinToneProtection: skinProtect,
                shadowDenoiseISO: capturedISO
            )

            // 3. 高定水印相框
            let finalImage = WatermarkRenderer.render(
                image: gradedImage,
                style: frameStyle,
                metadata: metadata
            )

            let needsReencode = (currentRatio != .full)
                || applyTone
                || (renderingProfile != .pureNegative)
                || (frameStyle != .none)
                || (apertureOverride != nil)
                || (rawData == nil)

            let finalData: Data?
            if needsReencode {
                finalData = MasterToneProcessor.encodePhotoData(
                    image: finalImage,
                    format: captureFormat,
                    sourceEXIFData: rawData,
                    quality: 0.95
                ) ?? finalImage.jpegData(compressionQuality: 0.94) ?? rawData
            } else {
                finalData = rawData
            }

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                    self.lastCapturedImage = finalImage
                    self.lastCapturedMetadata = metadata
                }
            }

            // 4. 存入内置观帧无损胶卷相册（保留 Display P3 高清原底片 + EXIF + 拍摄参数用于无损二次重调）
            FilmRollStore.shared.saveCapture(
                rendered: finalImage,
                original: rawImage,
                rawEXIFData: rawData,
                metadata: metadata,
                shootingMode: modeOverride,
                lutID: applyTone ? lutID : nil,
                optics: optics,
                renderingProfile: renderingProfile,
                aperturePreset: apertureOverride,
                watermarkStyle: frameStyle
            )

            // 5. 存入系统相册（如设置中开启“同时保留原图底片”，额外保存无滤镜原图）
            if saveOriginalToPhotos,
               needsReencode,
               let origData = rawData ?? MasterToneProcessor.encodePhotoData(image: rawImage, format: captureFormat, sourceEXIFData: nil, quality: 0.94) {
                self.savePhotoToLibrary(origData, customToast: nil)
            }
            if let finalData {
                let loc = LocalizationManager.shared
                let toast = customToast ?? (apertureOverride != nil
                    ? loc.t("大光圈 \(apertureText) 成片已保存", en: "Aperture \(apertureText) Saved", ja: "大口径 \(apertureText) 保存完了")
                    : nil)
                self.savePhotoToLibrary(finalData, customToast: toast)
            }
        }
    }
}
