import AVFoundation
import CoreGraphics
import Foundation

/// 机身物理握持方向（60Hz CoreMotion 重力传感滞回判定，零重载驱动全链路横屏拍摄）
enum CaptureOrientation: String, Equatable, Codable {
    case portrait
    case landscapeLeft      // 机身逆时针旋转90°（摄像头在左，充电口在右）
    case landscapeRight     // 机身顺时针旋转90°（摄像头在右，充电口在左）
    case portraitUpsideDown

    var isLandscape: Bool {
        self == .landscapeLeft || self == .landscapeRight
    }

    /// 竖屏锁定画布下，UI 按钮与 HUD 保持正向所需的 SwiftUI 旋转角度
    var uiRotationDegrees: Double {
        switch self {
        case .portrait: return 0
        case .landscapeLeft: return 90
        case .landscapeRight: return -90
        case .portraitUpsideDown: return 180
        }
    }

    /// iOS 17+ AVCaptureConnection.videoRotationAngle（保证成片 EXIF 与像素方向为真横屏）
    func videoRotationAngle(isFrontCamera: Bool) -> CGFloat {
        switch self {
        case .portrait:
            return 90
        case .portraitUpsideDown:
            return 270
        case .landscapeLeft:
            return isFrontCamera ? 180 : 0
        case .landscapeRight:
            return isFrontCamera ? 0 : 180
        }
    }

    /// iOS 16 兼容 AVCaptureVideoOrientation
    var avVideoOrientation: AVCaptureVideoOrientation {
        switch self {
        case .portrait: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        }
    }

    /// 慢门/连拍等视频流转图像时的 CGImagePropertyOrientation
    func cgImageOrientation(isFrontCamera: Bool) -> CGImagePropertyOrientation {
        if isFrontCamera {
            switch self {
            case .portrait: return .leftMirrored
            case .portraitUpsideDown: return .rightMirrored
            case .landscapeLeft: return .downMirrored
            case .landscapeRight: return .upMirrored
            }
        } else {
            switch self {
            case .portrait: return .right
            case .portraitUpsideDown: return .left
            case .landscapeLeft: return .up
            case .landscapeRight: return .down
            }
        }
    }

    var shortBadge: String {
        switch self {
        case .portrait: return "竖"
        case .landscapeLeft, .landscapeRight: return "横"
        case .portraitUpsideDown: return "倒"
        }
    }
}

/// 实时光学测光与防抖遥测数据（驱动专业级顶部光学遥测 HUD 与 AI 副驾决策）
struct OpticalTelemetry: Equatable {
    let equivalentFocalMM: Int
    let iso: Int
    let shutterSeconds: Double
    let shutterLabel: String
    let apertureLabel: String
    let exposureBias: Float
    let highlightClipRatio: Double
    let shadowCrushRatio: Double
    let handShakeRate: Double
    let isShakeWarning: Bool

    static let neutral = OpticalTelemetry(
        equivalentFocalMM: 24,
        iso: 100,
        shutterSeconds: 1.0 / 120.0,
        shutterLabel: "1/120s",
        apertureLabel: "f/1.8",
        exposureBias: 0,
        highlightClipRatio: 0,
        shadowCrushRatio: 0,
        handShakeRate: 0,
        isShakeWarning: false
    )
}

/// 自动识别的拍摄场景类别
enum SceneCategory: String, CaseIterable {
    case portrait = "人像"
    case pet = "萌宠"
    case stillLife = "静物"
    case topDown = "俯拍"
    case architecture = "建筑"
    case landscape = "风光"
    case night = "夜景"
    case scanning = "取景中"

    var symbolName: String {
        switch self {
        case .portrait: return "person.crop.rectangle"
        case .pet: return "pawprint.fill"
        case .stillLife: return "cube.transparent"
        case .topDown: return "viewfinder.circle"
        case .architecture: return "building.2"
        case .landscape: return "mountain.2"
        case .night: return "moon.stars"
        case .scanning: return "sparkles"
        }
    }
}

/// 8 档构图流派（智能导演 + 7 大当代摄影构图）
enum CompositionRule: String, CaseIterable, Identifiable, Codable {
    case auto = "智能"
    case goldenSpiral = "黄金螺旋"
    case negativeSpace = "视线留白"
    case frameInFrame = "框式"
    case diagonal = "对角线"
    case symmetry = "对称倒影"
    case leadingLines = "引导线"
    case ruleOfThirds = "三分法"

    var id: String { rawValue }
    var shortLabel: String { rawValue }
}

/// 6 大经典光学画幅比例（支持 4:3 全画幅、3:2 徕卡、16:9、1:1 哈苏中画幅、65:24 哈苏 XPan、2.39:1 变形宽银幕）
enum AspectRatioMode: String, CaseIterable, Identifiable, Codable {
    case full = "4:3"
    case leica3x2 = "3:2"
    case wide16x9 = "16:9"
    case square1x1 = "1:1"
    case xpan65x24 = "65:24"
    case cinema239 = "2.39:1"

    var id: String { rawValue }

    /// 兼容旧代码别名（v3.x MasterPhotographyLibrary 使用 .cinema235）
    static var cinema235: AspectRatioMode { .cinema239 }

    /// 目标裁切宽/高比（竖屏下 3:2 按 2:3 竖拍；横屏下 3:2 自动转为真横屏 3:2）
    var targetRatio: CGFloat? {
        targetRatio(isLandscape: false)
    }

    func targetRatio(isLandscape: Bool) -> CGFloat? {
        switch self {
        case .full: return nil
        case .leica3x2: return isLandscape ? (3.0 / 2.0) : (2.0 / 3.0)
        case .wide16x9: return isLandscape ? (16.0 / 9.0) : (9.0 / 16.0)
        case .square1x1: return 1.0
        case .xpan65x24: return 65.0 / 24.0
        case .cinema239: return 2.39
        }
    }

    var badgeSubtitle: String {
        switch self {
        case .full: return "4:3 FULL"
        case .leica3x2: return "3:2 LEICA"
        case .wide16x9: return "16:9 HD"
        case .square1x1: return "1:1 6×6"
        case .xpan65x24: return "65:24 XPAN"
        case .cinema239: return "2.39 SCOPE"
        }
    }

    var next: AspectRatioMode {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .full }
        return all[(idx + 1) % all.count]
    }
}

/// 真实胶片光学引擎参数（支持配方保存与实时/成片渲染）
struct FilmOpticsSettings: Equatable, Codable {
    var lutIntensity: Double = 0.88      // 0.0 ~ 1.0
    var grainAmount: Double = 0.16       // 0.0 ~ 1.0 真实银盐颗粒
    var halationAmount: Double = 0.14    // 0.0 ~ 1.0 电影高光红橙晕影
    var vignetteAmount: Double = 0.18    // 0.0 ~ 1.0 光学镜头暗角
    var warmthShift: Double = 0.0        // -1.0 ~ +1.0 微调色温

    static let subtle = FilmOpticsSettings(lutIntensity: 0.88, grainAmount: 0.14, halationAmount: 0.12, vignetteAmount: 0.16, warmthShift: 0.0)
    static let clean = FilmOpticsSettings(lutIntensity: 1.0, grainAmount: 0.0, halationAmount: 0.0, vignetteAmount: 0.0, warmthShift: 0.0)
}

/// 焦段 / 拍摄距离建议
enum ZoomSuggestion: Equatable {
    case none
    case zoomIn
    case zoomOut

    var label: String? {
        let loc = LocalizationManager.shared
        switch self {
        case .none: return nil
        case .zoomIn: return loc.t("拉近或切 2x", en: "Step closer / 2x", ja: "寄る / 2x")
        case .zoomOut: return loc.t("略退一步", en: "Step back", ja: "一歩引く")
        }
    }
}

/// 黄金螺旋象限方向
enum SpiralOrientation: Equatable {
    case topRight
    case topLeft
    case bottomRight
    case bottomLeft

    var focalPoint: CGPoint {
        switch self {
        case .topRight: return CGPoint(x: 0.618, y: 0.382)
        case .topLeft: return CGPoint(x: 0.382, y: 0.382)
        case .bottomRight: return CGPoint(x: 0.618, y: 0.618)
        case .bottomLeft: return CGPoint(x: 0.382, y: 0.618)
        }
    }
}

/// 视线/留白朝向
enum GazeDirection: Equatable {
    case none
    case left
    case right
}

/// 画面边缘杂物穿帮方向
enum ClutterEdge: String, Equatable, Hashable {
    case left = "左侧"
    case right = "右侧"
    case top = "顶部"
    case bottom = "底部"
}

/// CoreML YOLO11m 检测到的单个物体（已精确反算至屏幕可见归一化坐标系 [0, 1]×[0, 1]）
struct DetectedObject: Equatable, Identifiable {
    let id: String
    let label: String
    let zhLabel: String
    let confidence: Float
    let boundingBox: CGRect // 左上角原点 [0, 1] 屏幕可见归一化坐标
    var isBackgroundFurniture: Bool = false

    var center: CGPoint {
        CGPoint(x: boundingBox.midX, y: boundingBox.midY)
    }

    var area: CGFloat {
        boundingBox.width * boundingBox.height
    }
}

/// 精准人脸与眼部关键点检测结果（屏幕可见归一化坐标）
struct DetectedFace: Equatable {
    let boundingBox: CGRect
    /// 真实眼部中心点（优先来自 VNDetectFaceLandmarksRequest 左右眼均值，缺失时回退人脸 42% 高度）
    let eyeAnchor: CGPoint
    let hasPreciseEyeLandmark: Bool
    let yaw: Double?
}

/// iOS 17+ 任意前景主体像素抠图实例（突破 COCO 80 类限制，支持花卉/建筑/饰品/美食/雕塑等万物）
struct ForegroundSubject: Equatable {
    let boundingBox: CGRect // 屏幕可见归一化坐标
    let maskCentroid: CGPoint // 真实前景像素质心（比矩形框中心更贴合视觉重心）
    let coverageRatio: CGFloat
    let label: String
}

/// ByteTrack 持久化追踪后的主主体快照（全链路 60fps 屏幕可见归一化坐标）
struct TrackedSubjectState: Equatable {
    let trackID: Int
    let boundingBox: CGRect
    let anchor: CGPoint
    let label: String
    let rawClass: String
    let kind: TrackedSubjectKind
    let confidence: Float
    let isUserLocked: Bool
    let isConfirmed: Bool
}

enum TrackedSubjectKind: Equatable {
    case face
    case human
    case animal
    case yoloObject
    case foregroundSubject
    case manualBox
}

/// CoreML DeepLabV3 像素级场景分割结果
struct SemanticSegmentationSummary: Equatable {
    let skyRatio: Double
    let groundOrWaterRatio: Double
    let personRatio: Double
    let vegetationRatio: Double
    let architectureRatio: Double
    let estimatedHorizonY: CGFloat? // 归一化 Y [0, 1]

    static let empty = SemanticSegmentationSummary(
        skyRatio: 0,
        groundOrWaterRatio: 0,
        personRatio: 0,
        vegetationRatio: 0,
        architectureRatio: 0,
        estimatedHorizonY: nil
    )
}

/// 人像姿态导演诊断结果
struct PortraitPoseGuidance: Equatable {
    let isActive: Bool
    let cueText: String?
    let headPoint: CGPoint?
    let shoulderCenter: CGPoint?
    let hipCenter: CGPoint?
    let headroomRatio: CGFloat
    let hasJointCropWarning: Bool

    static let inactive = PortraitPoseGuidance(
        isActive: false,
        cueText: nil,
        headPoint: nil,
        shoulderCenter: nil,
        hipCenter: nil,
        headroomRatio: 0,
        hasJointCropWarning: false
    )
}

/// 实时光影、画面纯净度与 32 通道亮度直方图诊断结果
struct LightingDiagnosis: Equatable {
    let averageLuma: Double
    let overexposedRatio: Double
    let underexposedRatio: Double
    let isBacklit: Bool
    let backgroundCleanliness: Double
    let clutterEdges: [ClutterEdge]
    let lightingAlert: String?
    /// 32 通道归一化亮度直方图 [0, 1]，用于实时冰川蓝直方图展示
    let histogramBins: [Double]

    static let neutral = LightingDiagnosis(
        averageLuma: 0.5,
        overexposedRatio: 0,
        underexposedRatio: 0,
        isBacklit: false,
        backgroundCleanliness: 0.5,
        clutterEdges: [],
        lightingAlert: nil,
        histogramBins: [Double](repeating: 0.1, count: 32)
    )
}

/// 水平仪与机身姿态快照
struct HorizonStatus: Equatable {
    let rollDegrees: Double
    let isLevel: Bool
    let isTopDown: Bool
    let topDownOffset: CGPoint
    let orientation: CaptureOrientation

    init(
        rollDegrees: Double,
        isLevel: Bool,
        isTopDown: Bool,
        topDownOffset: CGPoint,
        orientation: CaptureOrientation = .portrait
    ) {
        self.rollDegrees = rollDegrees
        self.isLevel = isLevel
        self.isTopDown = isTopDown
        self.topDownOffset = topDownOffset
        self.orientation = orientation
    }

    static let neutral = HorizonStatus(
        rollDegrees: 0,
        isLevel: true,
        isTopDown: false,
        topDownOffset: .zero,
        orientation: .portrait
    )
}

/// 单帧多层视觉分析结果（全链路已对齐至屏幕可见归一化坐标系 [0, 1]×[0, 1]）
struct VisionFrameResult {
    let timestamp: CFTimeInterval
    let isDetectorTick: Bool
    let faceRects: [CGRect]
    let detectedFaces: [DetectedFace]
    let primaryFaceYaw: Double?
    let humanRects: [CGRect]
    let animalRects: [CGRect]
    let salientRects: [CGRect]
    let objectRects: [CGRect]
    let frameRects: [CGRect]
    let yoloObjects: [DetectedObject]
    let foregroundSubjects: [ForegroundSubject]
    /// 经 ByteTrack + 60Hz 光流/陀螺仪/One-Euro 滤波后的主追踪目标
    let primaryTrackedSubject: TrackedSubjectState?
    let trackedLockedBox: CGRect?
    let lockedObjectLabel: String?
    let segmentation: SemanticSegmentationSummary
    let portraitPose: PortraitPoseGuidance
    let visionHorizonDegrees: Double?
    let classifications: [(identifier: String, confidence: Float)]
    let lighting: LightingDiagnosis
    let aestheticDiagnosis: AestheticSceneDiagnosis
}

/// 大师模式选择状态
enum MasterSelectionMode: Equatable {
    case auto
    case manual(MasterStyle)

    var manualMaster: MasterStyle? {
        if case let .manual(master) = self { return master }
        return nil
    }

    var isAuto: Bool {
        if case .auto = self { return true }
        return false
    }
}

/// 倒计时自拍模式
enum SelfTimerMode: Int, CaseIterable, Identifiable {
    case off = 0
    case three = 3
    case ten = 10

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .off: return "OFF"
        case .three: return "3s"
        case .ten: return "10s"
        }
    }

    var next: SelfTimerMode {
        switch self {
        case .off: return .three
        case .three: return .ten
        case .ten: return .off
        }
    }
}

/// 输出给取景器 HUD 与状态层的构图反馈
struct CompositionFeedback: Equatable {
    let scene: SceneCategory
    let appliedRule: CompositionRule
    let activeMaster: MasterStyle
    let isMasterAutoMatched: Bool
    let score: Int
    let isOptimal: Bool
    let detectedElements: [SemanticTag]
    let subjectRect: CGRect?
    let subjectAnchor: CGPoint?
    let targetAnchor: CGPoint?
    let framingBox: CGRect?
    let spiralOrientation: SpiralOrientation
    let gazeDirection: GazeDirection
    let alignmentVector: CGVector
    let zoomSuggestion: ZoomSuggestion
    let horizon: HorizonStatus
    let lighting: LightingDiagnosis
    let portraitPose: PortraitPoseGuidance
    let isTargetLocked: Bool
    let lockedTargetLabel: String?
    /// 当前识别并追踪到的主体名称（如「人像 · 眼部」「猫咪」「咖啡杯」「前景主体」）
    let subjectLabel: String?
    let primaryHint: String
    let secondaryHint: String?
    let aestheticDiagnosis: AestheticSceneDiagnosis

    static let initial = CompositionFeedback(
        scene: .scanning,
        appliedRule: .goldenSpiral,
        activeMaster: MasterPhotographyLibrary.defaultMaster,
        isMasterAutoMatched: true,
        score: 0,
        isOptimal: false,
        detectedElements: [],
        subjectRect: nil,
        subjectAnchor: nil,
        targetAnchor: nil,
        framingBox: nil,
        spiralOrientation: .topRight,
        gazeDirection: .none,
        alignmentVector: .zero,
        zoomSuggestion: .none,
        horizon: .neutral,
        lighting: .neutral,
        portraitPose: .inactive,
        isTargetLocked: false,
        lockedTargetLabel: nil,
        subjectLabel: nil,
        primaryHint: LocalizationManager.shared.t("GS 全域美学引擎已就绪，对准主体", en: "GS Universal Aesthetic Ready", ja: "GS 美学エンジン待機中"),
        secondaryHint: nil,
        aestheticDiagnosis: .empty
    )
}
