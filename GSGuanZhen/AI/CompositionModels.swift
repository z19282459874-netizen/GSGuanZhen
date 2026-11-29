import CoreGraphics
import Foundation

/// 自动识别的拍摄场景类别
enum SceneCategory: String, CaseIterable {
    case portrait = "人像"
    case stillLife = "静物"
    case topDown = "俯拍"
    case landscape = "风景"
    case scanning = "取景中"

    var symbolName: String {
        switch self {
        case .portrait: return "person.crop.rectangle"
        case .stillLife: return "cube.transparent"
        case .topDown: return "viewfinder.circle"
        case .landscape: return "mountain.2"
        case .scanning: return "sparkles"
        }
    }
}

/// 构图模式（支持自动决策或手动锁定）
enum CompositionRule: String, CaseIterable, Identifiable {
    case auto = "智能"
    case ruleOfThirds = "三分法"
    case center = "中心"

    var id: String { rawValue }
}

/// 焦段 / 拍摄距离建议
enum ZoomSuggestion: Equatable {
    case none
    case zoomIn
    case zoomOut

    var label: String? {
        switch self {
        case .none: return nil
        case .zoomIn: return "拉近一点"
        case .zoomOut: return "退远一点"
        }
    }
}

/// 水平仪与机身姿态快照
struct HorizonStatus: Equatable {
    /// 竖屏握持下的左右滚转倾角（度），0° 为完全水平
    let rollDegrees: Double
    /// 是否处于水平容差内（±2.2°）
    let isLevel: Bool
    /// 是否处于俯拍姿态（适合美食/桌面静物）
    let isTopDown: Bool
    /// 俯拍时的二维倾斜偏移，范围约 [-1, 1]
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
    let humanRects: [CGRect]
    let salientRects: [CGRect]
    /// Vision 检测到的视觉地平线角度（度），无明显地平线时为 nil
    let visionHorizonDegrees: Double?
    /// VNClassifyImageRequest 端侧场景/物体分类原始结果
    let classifications: [(identifier: String, confidence: Float)]
}

/// 输出给取景器 UI 的实时构图引导状态
struct CompositionFeedback: Equatable {
    let scene: SceneCategory
    let appliedRule: CompositionRule
    let score: Int
    let isOptimal: Bool
    /// 实时识别到的画面语义元素（如 山峦、云雾、水面、天空、花卉、美食 等）
    let detectedElements: [SemanticTag]
    /// 主体边界框（归一化坐标，左上角为 (0, 0)）
    let subjectRect: CGRect?
    /// 主体视觉中心（人像取眼/头心，其他取几何中心）
    let subjectAnchor: CGPoint?
    /// 推荐对齐的目标构图锚点
    let targetAnchor: CGPoint?
    /// 从主体指向目标锚点的归一化位移向量
    let alignmentVector: CGVector
    let zoomSuggestion: ZoomSuggestion
    let horizon: HorizonStatus
    /// 主引导提示语
    let primaryHint: String
    /// 次级补充提示（例如水平、留白或元素专属构图贴士）
    let secondaryHint: String?

    static let initial = CompositionFeedback(
        scene: .scanning,
        appliedRule: .ruleOfThirds,
        score: 0,
        isOptimal: false,
        detectedElements: [],
        subjectRect: nil,
        subjectAnchor: nil,
        targetAnchor: nil,
        alignmentVector: .zero,
        zoomSuggestion: .none,
        horizon: .neutral,
        primaryHint: "对准拍摄主体，AI 正在构图",
        secondaryHint: nil
    )
}
