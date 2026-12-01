import CoreGraphics
import Foundation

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
enum CompositionRule: String, CaseIterable, Identifiable {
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

/// 画幅比例（含电影感宽画幅，实拍成片自动按比例裁切）
enum AspectRatioMode: String, CaseIterable, Identifiable {
    case full = "4:3"
    case wide16x9 = "16:9"
    case cinema235 = "2.35:1"

    var id: String { rawValue }

    /// 竖屏握持下画幅宽/高比；宽画幅在竖屏取景器里表现为横向电影遮幅（横屏感大片）
    var targetRatio: CGFloat? {
        switch self {
        case .full: return nil
        case .wide16x9: return 16.0 / 9.0
        case .cinema235: return 2.35
        }
    }

    var next: AspectRatioMode {
        switch self {
        case .full: return .wide16x9
        case .wide16x9: return .cinema235
        case .cinema235: return .full
        }
    }
}

/// 焦段 / 拍摄距离建议
enum ZoomSuggestion: Equatable {
    case none
    case zoomIn
    case zoomOut

    var label: String? {
        switch self {
        case .none: return nil
        case .zoomIn: return "拉近或切 2x"
        case .zoomOut: return "略退一步"
        }
    }
}

/// 黄金螺旋象限方向（自动随主体位置翻转）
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
    case left   // 面向画面左侧 → 应在左侧留出大面积呼吸负空间
    case right  // 面向画面右侧 → 应在右侧留出大面积呼吸负空间
}

/// 画面边缘杂物穿帮方向
enum ClutterEdge: String, Equatable, Hashable {
    case left = "左侧"
    case right = "右侧"
    case top = "顶部"
    case bottom = "底部"
}

/// 实时光影与画面纯净度诊断结果
struct LightingDiagnosis: Equatable {
    /// 整体平均亮度 [0, 1]
    let averageLuma: Double
    /// 过曝高光像素占比 [0, 1]
    let overexposedRatio: Double
    /// 暗部死黑占比 [0, 1]
    let underexposedRatio: Double
    /// 是否逆光/剪影光比
    let isBacklit: Bool
    /// 背景纯净度（0 杂乱 ~ 1 极简干净，用于触发负空间极简构图）
    let backgroundCleanliness: Double
    /// 检测到的边缘杂物穿帮方向
    let clutterEdges: [ClutterEdge]
    /// 简洁光影状态标签（如 "过曝预警" / "逆光剪影" / "暗光稳持" / nil）
    let lightingAlert: String?

    static let neutral = LightingDiagnosis(
        averageLuma: 0.5,
        overexposedRatio: 0,
        underexposedRatio: 0,
        isBacklit: false,
        backgroundCleanliness: 0.5,
        clutterEdges: [],
        lightingAlert: nil
    )
}

/// 水平仪与机身姿态快照
struct HorizonStatus: Equatable {
    let rollDegrees: Double
    let isLevel: Bool
    let isTopDown: Bool
    let topDownOffset: CGPoint

    static let neutral = HorizonStatus(
        rollDegrees: 0,
        isLevel: true,
        isTopDown: false,
        topDownOffset: .zero
    )
}

/// 单帧 Vision 视觉分析原始结果（均已转换为左上角为原点的 [0, 1] 归一化坐标）
struct VisionFrameResult {
    let faceRects: [CGRect]
    /// 主人脸左右偏航角（弧度，正值朝右，负值朝左）
    let primaryFaceYaw: Double?
    let humanRects: [CGRect]
    /// VNRecognizeAnimalsRequest 精准猫狗定位框
    let animalRects: [CGRect]
    let salientRects: [CGRect]
    /// VNGenerateObjectnessBasedSaliencyImageRequest 检测到的多物体边界（用于辅助杂物穿帮检测）
    let objectRects: [CGRect]
    /// VNDetectRectanglesRequest 检测到的门框/窗框/建筑几何框
    let frameRects: [CGRect]
    /// Vision 检测到的视觉地平线角度（度）
    let visionHorizonDegrees: Double?
    /// VNClassifyImageRequest 端侧场景/物体分类原始结果
    let classifications: [(identifier: String, confidence: Float)]
    /// 像素级光影/杂物/纯净度诊断
    let lighting: LightingDiagnosis
}

/// 大师模式选择状态：AI 自动匹配世界大师 / 手动锁定指定大师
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

/// 输出给取景器 UI 的实时构图引导状态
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
    /// 框式构图检测到的真实外框（门窗/拱门/几何框架）
    let framingBox: CGRect?
    /// 黄金螺旋自适应象限
    let spiralOrientation: SpiralOrientation
    /// 视线留白方向
    let gazeDirection: GazeDirection
    let alignmentVector: CGVector
    let zoomSuggestion: ZoomSuggestion
    let horizon: HorizonStatus
    let lighting: LightingDiagnosis
    let primaryHint: String
    let secondaryHint: String?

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
        primaryHint: "世界大师观帧引擎已就绪，对准主体",
        secondaryHint: nil
    )
}
