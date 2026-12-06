import Foundation
import SwiftUI

/// 五大旗舰拍摄模式（快门上方极简滑动模式条）
enum ShootingMode: String, CaseIterable, Identifiable, Codable {
    case photo = "photo"
    case smartHDR = "smart_hdr"
    case aperture = "aperture"
    case longExposure = "long_exposure"
    case burst = "burst"

    var id: String { rawValue }

    var localizedTitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .photo: return loc.t("照片", en: "PHOTO", ja: "写真")
        case .smartHDR: return loc.t("智能 HDR", en: "HDR", ja: "HDR")
        case .aperture: return loc.t("大光圈", en: "APERTURE", ja: "大口径")
        case .longExposure: return loc.t("慢门", en: "SLOW", ja: "スロー")
        case .burst: return loc.t("AI 连拍", en: "BURST", ja: "AI 連写")
        }
    }

    var symbolName: String {
        switch self {
        case .photo: return "camera"
        case .smartHDR: return "sun.max.trianglebadge.exclamationmark"
        case .aperture: return "camera.aperture"
        case .longExposure: return "sparkles.rectangle.stack"
        case .burst: return "square.stack.3d.forward.dottedline"
        }
    }
}

/// 大光圈光学散景档位（模拟经典徕卡/蔡司镜头盘状虚化）
enum AperturePreset: String, CaseIterable, Identifiable, Codable {
    case f10 = "f/1.0"
    case f14 = "f/1.4"
    case f20 = "f/2.0"
    case f28 = "f/2.8"
    case f40 = "f/4.0"
    case f56 = "f/5.6"

    var id: String { rawValue }

    var fNumber: Double {
        switch self {
        case .f10: return 1.0
        case .f14: return 1.4
        case .f20: return 2.0
        case .f28: return 2.8
        case .f40: return 4.0
        case .f56: return 5.6
        }
    }

    /// 对应 4032px 参考边长下的物理散景盘半径（点像素归一化强度）
    var normalizedBlurStrength: Double {
        switch self {
        case .f10: return 1.00
        case .f14: return 0.78
        case .f20: return 0.56
        case .f28: return 0.38
        case .f40: return 0.24
        case .f56: return 0.14
        }
    }

    var lensSignature: String {
        switch self {
        case .f10: return "Noctilux 50"
        case .f14: return "Summilux 35"
        case .f20: return "Summicron 50"
        case .f28: return "Elmarit 28"
        case .f40: return "Macro 90"
        case .f56: return "Street 35"
        }
    }
}

/// 手持流光慢门计算模式
enum LongExposureStyle: String, CaseIterable, Identifiable, Codable {
    case silkyWater = "silky"
    case lightTrails = "trails"
    case nightStack = "night"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .silkyWater: return loc.t("丝绸流水", en: "Silky", ja: "シルク水流")
        case .lightTrails: return loc.t("城市车轨", en: "Trails", ja: "光跡")
        case .nightStack: return loc.t("夜景降噪", en: "Night", ja: "夜景スタック")
        }
    }

    var symbolName: String {
        switch self {
        case .silkyWater: return "water.waves"
        case .lightTrails: return "car.rear.waves.up"
        case .nightStack: return "moon.stars.fill"
        }
    }
}

/// 手持慢门曝光时长
enum LongExposureDuration: Double, CaseIterable, Identifiable, Codable {
    case halfSec = 0.5
    case oneSec = 1.0
    case twoSec = 2.0
    case fourSec = 4.0

    var id: Double { rawValue }

    var label: String {
        rawValue < 1.0 ? "0.5s" : "\(Int(rawValue))s"
    }
}

/// AI 优选连拍张数
enum BurstShotCount: Int, CaseIterable, Identifiable, Codable {
    case five = 5
    case eight = 8

    var id: Int { rawValue }

    var label: String {
        let loc = LocalizationManager.shared
        return loc.t("\(rawValue) 张优选", en: "\(rawValue) Shots", ja: "\(rawValue) 枚厳選")
    }
}

/// 照片编码格式偏好（均完整保留 Display P3 广色域与原始 EXIF/GPS 元数据）
enum PhotoCaptureFormat: String, CaseIterable, Identifiable, Codable {
    case heif = "heif"
    case jpeg = "jpeg"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .heif: return loc.t("HEIF 广色域 (推荐)", en: "HEIF P3 (Recommended)", ja: "HEIF 広色域 (推奨)")
        case .jpeg: return loc.t("JPEG 广色域 (通用)", en: "JPEG P3 (Universal)", ja: "JPEG 広色域 (汎用)")
        }
    }
}

/// v7.0 成片光学渲染质感档位（消除生硬数码锐化，赋予光学镜头微反差与高光滚落）
enum OpticalRenderingProfile: String, CaseIterable, Identifiable, Codable {
    case organicOptical = "organic_optical"
    case crispVivid = "crisp_vivid"
    case pureNegative = "pure_negative"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .organicOptical: return loc.t("光学自然", en: "Organic", ja: "光学自然")
        case .crispVivid: return loc.t("通透鲜明", en: "Vivid", ja: "クリア鮮明")
        case .pureNegative: return loc.t("纯净底片", en: "Pure", ja: "ピュア")
        }
    }

    var localizedSubtitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .organicOptical:
            return loc.t("推荐：柔和高光滚落 + 立体光学微反差 + 消除数码过锐", en: "Recommended: smooth highlight roll-off, rich micro-contrast, zero digital crunch", ja: "推奨：滑らかなハイライトロールオフと自然な立体感")
        case .crispVivid:
            return loc.t("更高清透度与暗部锚定，适合风光建筑与阳光晴天直出", en: "Enhanced clarity & clean dynamic punch for landscapes and daylight", ja: "風景・晴天向けのクリアで立体的な発色")
        case .pureNegative:
            return loc.t("最小化曲线干预，最大程度保留传感器原始影调与后期空间", en: "Minimal tonal intervention preserving authentic sensor response", ja: "センサー本来の階調をそのまま残す最小補正")
        }
    }
}

/// AI 追踪防抖灵敏度档位
enum AITrackingSensitivity: String, CaseIterable, Identifiable, Codable {
    case steady = "steady"
    case balanced = "balanced"
    case responsive = "responsive"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .steady: return loc.t("稳重防抖", en: "Steady", ja: "安定重視")
        case .balanced: return loc.t("均衡精准", en: "Balanced", ja: "バランス")
        case .responsive: return loc.t("敏捷跟焦", en: "Fast", ja: "高速追従")
        }
    }

    var minCutoff: Double {
        switch self {
        case .steady: return 0.78
        case .balanced: return 1.15
        case .responsive: return 1.65
        }
    }

    var beta: Double {
        switch self {
        case .steady: return 0.065
        case .balanced: return 0.095
        case .responsive: return 0.145
        }
    }

    var anchorDeadzone: Double {
        switch self {
        case .steady: return 0.0042
        case .balanced: return 0.0028
        case .responsive: return 0.0016
        }
    }
}

/// 全局持久化设置仓库（UserDefaults）：记住所有拍摄与偏好设置，重启 App 零丢失
final class AppSettingsStore: ObservableObject {
    static let shared = AppSettingsStore()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let isMetalLUTPreviewEnabled = "gs_v42_metal_lut_preview"
        static let saveOriginalCopy = "gs_v42_save_original_copy"
        static let mirrorFrontCamera = "gs_v42_mirror_front"
        static let captureFormat = "gs_v42_capture_format"
        static let hapticsEnabled = "gs_v42_haptics_enabled"
        static let aiSensitivity = "gs_v42_ai_sensitivity"
        static let performanceMode = "gs_v52_performance_mode"
        static let aspectRatio = "gs_v42_aspect_ratio"
        static let selectedLUTID = "gs_v42_selected_lut"
        static let isMasterToneEnabled = "gs_v42_master_tone_enabled"
        static let isAutoFilmLookEnabled = "gs_v51_auto_film_look_enabled"
        static let watermarkStyle = "gs_v42_watermark_style"
        static let shutterSound = "gs_v42_shutter_sound"
        static let isAIEnabled = "gs_v42_ai_enabled"
        static let isHistogramVisible = "gs_v42_histogram_visible"
        static let isAutoShutterEnabled = "gs_v42_auto_shutter_enabled"
        static let filmOptics = "gs_v42_film_optics"
        static let shootingMode = "gs_v42_shooting_mode"
        static let aperturePreset = "gs_v42_aperture_preset"
        static let longExposureStyle = "gs_v42_long_exp_style"
        static let longExposureDuration = "gs_v42_long_exp_duration"
        static let burstCount = "gs_v42_burst_count"
        static let aiAutopilotEnabled = "gs_v60_ai_autopilot"
        static let showOpticalTelemetry = "gs_v60_optical_telemetry"
        static let opticalRenderingProfile = "gs_v70_optical_rendering_profile"
        static let skinToneProtection = "gs_v70_skin_tone_protection"
        static let autoShadowDenoise = "gs_v70_auto_shadow_denoise"
        static let favoriteLUTIDs = "gs_v70_favorite_lut_ids"
        static let zenViewfinderMode = "gs_v70_zen_viewfinder_mode"
        static let syncTemplateParameters = "gs_v81_sync_template_params"
        static let recentTemplateIDs = "gs_v81_recent_templates"
    }

    @Published var isMetalLUTPreviewEnabled: Bool {
        didSet { defaults.set(isMetalLUTPreviewEnabled, forKey: Keys.isMetalLUTPreviewEnabled) }
    }

    @Published var saveOriginalCopy: Bool {
        didSet { defaults.set(saveOriginalCopy, forKey: Keys.saveOriginalCopy) }
    }

    @Published var mirrorFrontCamera: Bool {
        didSet { defaults.set(mirrorFrontCamera, forKey: Keys.mirrorFrontCamera) }
    }

    @Published var captureFormat: PhotoCaptureFormat {
        didSet { defaults.set(captureFormat.rawValue, forKey: Keys.captureFormat) }
    }

    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            AcousticHapticEngine.shared.isHapticsEnabled = hapticsEnabled
        }
    }

    @Published var aiSensitivity: AITrackingSensitivity {
        didSet { defaults.set(aiSensitivity.rawValue, forKey: Keys.aiSensitivity) }
    }

    @Published var performanceMode: PerformanceMode {
        didSet {
            defaults.set(performanceMode.rawValue, forKey: Keys.performanceMode)
            ThermalPerformanceGovernor.shared.updateUserMode(performanceMode)
        }
    }

    // 拍摄记忆属性
    var savedAspectRatio: AspectRatioMode {
        get { AspectRatioMode(rawValue: defaults.string(forKey: Keys.aspectRatio) ?? "") ?? .full }
        set { defaults.set(newValue.rawValue, forKey: Keys.aspectRatio) }
    }

    var savedLUTID: String? {
        get { defaults.string(forKey: Keys.selectedLUTID) }
        set {
            if let v = newValue {
                defaults.set(v, forKey: Keys.selectedLUTID)
            } else {
                defaults.removeObject(forKey: Keys.selectedLUTID)
            }
        }
    }

    var savedMasterToneEnabled: Bool {
        get { defaults.object(forKey: Keys.isMasterToneEnabled) == nil ? true : defaults.bool(forKey: Keys.isMasterToneEnabled) }
        set { defaults.set(newValue, forKey: Keys.isMasterToneEnabled) }
    }

    var savedAutoFilmLookEnabled: Bool {
        get { defaults.bool(forKey: Keys.isAutoFilmLookEnabled) }
        set { defaults.set(newValue, forKey: Keys.isAutoFilmLookEnabled) }
    }

    var savedWatermarkStyle: WatermarkFrameStyle {
        get { WatermarkFrameStyle(rawValue: defaults.string(forKey: Keys.watermarkStyle) ?? "") ?? .none }
        set { defaults.set(newValue.rawValue, forKey: Keys.watermarkStyle) }
    }

    var savedShutterSound: ShutterSoundProfile {
        get { ShutterSoundProfile(rawValue: defaults.string(forKey: Keys.shutterSound) ?? "") ?? .leicaM }
        set { defaults.set(newValue.rawValue, forKey: Keys.shutterSound) }
    }

    var savedAIEnabled: Bool {
        get { defaults.object(forKey: Keys.isAIEnabled) == nil ? true : defaults.bool(forKey: Keys.isAIEnabled) }
        set { defaults.set(newValue, forKey: Keys.isAIEnabled) }
    }

    var savedHistogramVisible: Bool {
        get { defaults.bool(forKey: Keys.isHistogramVisible) }
        set { defaults.set(newValue, forKey: Keys.isHistogramVisible) }
    }

    var savedAutoShutterEnabled: Bool {
        get { defaults.bool(forKey: Keys.isAutoShutterEnabled) }
        set { defaults.set(newValue, forKey: Keys.isAutoShutterEnabled) }
    }

    var savedFilmOptics: FilmOpticsSettings {
        get {
            guard let data = defaults.data(forKey: Keys.filmOptics),
                  let decoded = try? JSONDecoder().decode(FilmOpticsSettings.self, from: data) else {
                return .subtle
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.filmOptics)
            }
        }
    }

    var savedShootingMode: ShootingMode {
        get { ShootingMode(rawValue: defaults.string(forKey: Keys.shootingMode) ?? "") ?? .photo }
        set { defaults.set(newValue.rawValue, forKey: Keys.shootingMode) }
    }

    var savedAperturePreset: AperturePreset {
        get { AperturePreset(rawValue: defaults.string(forKey: Keys.aperturePreset) ?? "") ?? .f14 }
        set { defaults.set(newValue.rawValue, forKey: Keys.aperturePreset) }
    }

    var savedLongExposureStyle: LongExposureStyle {
        get { LongExposureStyle(rawValue: defaults.string(forKey: Keys.longExposureStyle) ?? "") ?? .silkyWater }
        set { defaults.set(newValue.rawValue, forKey: Keys.longExposureStyle) }
    }

    var savedLongExposureDuration: LongExposureDuration {
        get {
            let v = defaults.double(forKey: Keys.longExposureDuration)
            return LongExposureDuration(rawValue: v) ?? .twoSec
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.longExposureDuration) }
    }

    @Published var showOpticalTelemetry: Bool {
        didSet { defaults.set(showOpticalTelemetry, forKey: Keys.showOpticalTelemetry) }
    }

    @Published var opticalRenderingProfile: OpticalRenderingProfile {
        didSet { defaults.set(opticalRenderingProfile.rawValue, forKey: Keys.opticalRenderingProfile) }
    }

    @Published var isSkinToneProtectionEnabled: Bool {
        didSet { defaults.set(isSkinToneProtectionEnabled, forKey: Keys.skinToneProtection) }
    }

    @Published var isAutoShadowDenoiseEnabled: Bool {
        didSet { defaults.set(isAutoShadowDenoiseEnabled, forKey: Keys.autoShadowDenoise) }
    }

    @Published var favoriteLUTIDs: [String] {
        didSet { defaults.set(favoriteLUTIDs, forKey: Keys.favoriteLUTIDs) }
    }

    @Published var isZenViewfinderMode: Bool {
        didSet { defaults.set(isZenViewfinderMode, forKey: Keys.zenViewfinderMode) }
    }

    /// 选中拍摄模板时是否同步应用推荐焦段、画幅、拍摄模式与推荐胶片 LUT（用户随时可自由微调，不锁死）
    @Published var syncTemplateParameters: Bool {
        didSet { defaults.set(syncTemplateParameters, forKey: Keys.syncTemplateParameters) }
    }

    @Published var recentTemplateIDs: [String] {
        didSet { defaults.set(recentTemplateIDs, forKey: Keys.recentTemplateIDs) }
    }

    func recordRecentTemplate(_ id: String) {
        var next = recentTemplateIDs.filter { $0 != id }
        next.insert(id, at: 0)
        if next.count > 6 { next = Array(next.prefix(6)) }
        recentTemplateIDs = next
    }

    func isFavoriteLUT(_ id: String) -> Bool {
        favoriteLUTIDs.contains(id)
    }

    func toggleFavoriteLUT(_ id: String) {
        if let idx = favoriteLUTIDs.firstIndex(of: id) {
            favoriteLUTIDs.remove(at: idx)
        } else {
            favoriteLUTIDs.insert(id, at: 0)
        }
    }

    var savedAIAutopilotEnabled: Bool {
        get { defaults.bool(forKey: Keys.aiAutopilotEnabled) }
        set { defaults.set(newValue, forKey: Keys.aiAutopilotEnabled) }
    }

    var savedBurstCount: BurstShotCount {
        get { BurstShotCount(rawValue: defaults.integer(forKey: Keys.burstCount)) ?? .five }
        set { defaults.set(newValue.rawValue, forKey: Keys.burstCount) }
    }

    private init() {
        let metalDefault = defaults.object(forKey: Keys.isMetalLUTPreviewEnabled) == nil
            ? true
            : defaults.bool(forKey: Keys.isMetalLUTPreviewEnabled)
        let mirrorDefault = defaults.object(forKey: Keys.mirrorFrontCamera) == nil
            ? true
            : defaults.bool(forKey: Keys.mirrorFrontCamera)
        let hapticDefault = defaults.object(forKey: Keys.hapticsEnabled) == nil
            ? true
            : defaults.bool(forKey: Keys.hapticsEnabled)

        let telemetryDefault = defaults.object(forKey: Keys.showOpticalTelemetry) == nil
            ? true
            : defaults.bool(forKey: Keys.showOpticalTelemetry)
        let skinDefault = defaults.object(forKey: Keys.skinToneProtection) == nil
            ? true
            : defaults.bool(forKey: Keys.skinToneProtection)
        let denoiseDefault = defaults.object(forKey: Keys.autoShadowDenoise) == nil
            ? true
            : defaults.bool(forKey: Keys.autoShadowDenoise)
        let savedFavs = defaults.stringArray(forKey: Keys.favoriteLUTIDs) ?? [
            "fuji_classic_chrome",
            "kodak_portra_400",
            "leica_chrome",
            "cinestill_800t",
            "leica_mono_hc"
        ]

        self.isMetalLUTPreviewEnabled = metalDefault
        self.saveOriginalCopy = defaults.bool(forKey: Keys.saveOriginalCopy)
        self.mirrorFrontCamera = mirrorDefault
        self.captureFormat = PhotoCaptureFormat(rawValue: defaults.string(forKey: Keys.captureFormat) ?? "") ?? .heif
        self.hapticsEnabled = hapticDefault
        self.aiSensitivity = AITrackingSensitivity(rawValue: defaults.string(forKey: Keys.aiSensitivity) ?? "") ?? .balanced
        self.performanceMode = PerformanceMode(rawValue: defaults.string(forKey: Keys.performanceMode) ?? "") ?? .balanced
        self.showOpticalTelemetry = telemetryDefault
        self.opticalRenderingProfile = OpticalRenderingProfile(rawValue: defaults.string(forKey: Keys.opticalRenderingProfile) ?? "") ?? .organicOptical
        self.isSkinToneProtectionEnabled = skinDefault
        self.isAutoShadowDenoiseEnabled = denoiseDefault
        let syncTemplateDefault = defaults.object(forKey: Keys.syncTemplateParameters) == nil
            ? true
            : defaults.bool(forKey: Keys.syncTemplateParameters)
        let savedRecents = defaults.stringArray(forKey: Keys.recentTemplateIDs) ?? []

        self.favoriteLUTIDs = savedFavs
        self.isZenViewfinderMode = defaults.bool(forKey: Keys.zenViewfinderMode)
        self.syncTemplateParameters = syncTemplateDefault
        self.recentTemplateIDs = savedRecents

        AcousticHapticEngine.shared.isHapticsEnabled = hapticDefault
        ThermalPerformanceGovernor.shared.updateUserMode(self.performanceMode)
    }
}

/// 性能与温控模式（v5.2 冰芯双轨调度）
enum PerformanceMode: String, CaseIterable, Identifiable, Codable {
    case extreme = "extreme"
    case balanced = "balanced"
    case cool = "cool"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .extreme: return loc.t("极致", en: "Extreme", ja: "最高性能")
        case .balanced: return loc.t("均衡", en: "Balanced", ja: "バランス")
        case .cool: return loc.t("冷静省电", en: "Cool", ja: "省電力")
        }
    }

    var localizedSubtitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .extreme:
            return loc.t("优先全旗舰重轨模型与 60fps 渲染，机身过热时仍自动护航", en: "Prioritizes flagship Pro models & 60fps; auto-protects on overheat", ja: "高精度モデルと60fps優先、発熱時は自動保護")
        case .balanced:
            return loc.t("推荐：日常采用清凉高速轻轨 + 60fps 原生 Metal 渲染，静止智能巡航", en: "Recommended: cool Lite AI track + 60fps native Metal + idle cruise", ja: "推奨：軽量高速AI＋60fps Metal＋静止省電力")
        case .cool:
            return loc.t("全程清凉轻轨 + 30fps 滤镜渲染，续航与温控表现最佳", en: "Full-time Lite AI track + 30fps LUT preview for maximum battery & coolness", ja: "常時軽量AI＋30fps描画で発熱・消費電力を最小化")
        }
    }
}
