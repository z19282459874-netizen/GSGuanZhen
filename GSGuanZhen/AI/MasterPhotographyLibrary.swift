import CoreGraphics
import Foundation

/// 8 大全题材摄影美学领域（融合全球摄影史共通视觉法则）
enum MasterSubjectDomain: String, CaseIterable, Identifiable {
    case mountain = "山岳风光"
    case waterSea = "水与海"
    case skyCloud = "天与云"
    case portrait = "情绪人像"
    case street = "纪实街拍"
    case animal = "生态萌宠"
    case stillLife = "静物器物"
    case architecture = "建筑空间"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .mountain: return "mountain.2.fill"
        case .waterSea: return "water.waves"
        case .skyCloud: return "cloud.sun.fill"
        case .portrait: return "person.crop.rectangle.fill"
        case .street: return "figure.walk"
        case .animal: return "pawprint.fill"
        case .stillLife: return "cube.fill"
        case .architecture: return "building.columns.fill"
        }
    }
}

/// 纯净光学影调预设（仅作为未选 3D LUT 且开启 AI 自动配片时的回退影调，全站无个人署名）
enum MasterTonePreset: String, CaseIterable, Identifiable, Equatable {
    case natural = "原片自然"
    case adamsNoir = "高反差银盐黑白"
    case fanHoNoir = "戏剧明暗黑白"
    case silverMinimal = "极简银灰"
    case inkWash = "东方水墨青"
    case japaneseAiry = "空气感清透"
    case kodachrome = "经典暖胶片"
    case warmFilm = "古典油画暖"
    case turnerGold = "霞光鎏金"
    case shinkaiSky = "晴空通透蓝"
    case coastalVivid = "海岸蔚蓝"
    case nordicEpic = "冷峻史诗蓝"
    case kennaMist = "静谧晨雾冷"
    case cinematicTealOrange = "电影青橙"
    case morandiMuted = "低饱和柔和"
    case wesPastel = "复古粉彩"

    var id: String { rawValue }

    var isMonochrome: Bool {
        switch self {
        case .adamsNoir, .fanHoNoir, .silverMinimal:
            return true
        default:
            return false
        }
    }

    /// 供 UI 色卡胶囊展示的代表色 RGB (0~1)
    var swatchRGB: (Double, Double, Double) {
        switch self {
        case .natural: return (0.85, 0.85, 0.85)
        case .adamsNoir: return (0.28, 0.28, 0.30)
        case .fanHoNoir: return (0.42, 0.36, 0.28)
        case .silverMinimal: return (0.68, 0.70, 0.73)
        case .inkWash: return (0.42, 0.62, 0.60)
        case .japaneseAiry: return (0.76, 0.88, 0.92)
        case .kodachrome: return (0.88, 0.52, 0.32)
        case .warmFilm: return (0.85, 0.66, 0.42)
        case .turnerGold: return (0.95, 0.72, 0.34)
        case .shinkaiSky: return (0.32, 0.68, 0.98)
        case .coastalVivid: return (0.20, 0.66, 0.86)
        case .nordicEpic: return (0.36, 0.56, 0.72)
        case .kennaMist: return (0.64, 0.74, 0.82)
        case .cinematicTealOrange: return (0.28, 0.68, 0.66)
        case .morandiMuted: return (0.76, 0.71, 0.65)
        case .wesPastel: return (0.94, 0.72, 0.68)
        }
    }
}

/// 取景器矢量构图几何骨架
enum MasterOverlayGeometry: Equatable {
    case standard(CompositionRule)
    /// 定制地平线分割（0.50 极简中分、0.76 低地平线戏剧天幕、0.66 下三分东方留白）
    case horizonSplit(ratio: CGFloat, upperLabel: String, lowerLabel: String)
    /// 古典静物黄金三角稳定构图
    case goldenTriangle
    /// 戏剧光影斜切与暗部框景
    case dynamicDiagonalSlash
    /// 绝对中轴对称（双轴+中心十字靶心）
    case centerAxisStrict
    /// 三层纵深（前景锚点 - 中景主体 - 远景天空）
    case layeredForeground
    /// 生态/萌宠齐眼平视水平带
    case eyeLevelBand(y: CGFloat)
    /// 建筑平行秩序网格
    case architecturalGrid
}

/// 单条 GS 全域融合美学语法定义（内部由 GS 全域美学大脑自动调度，对外不署任何个人名字）
struct MasterStyle: Identifiable, Equatable {
    let id: String
    /// 对外展示的纯净构图语法名称（4 字以内，用于 AI 胶囊与水印）
    let name: String
    let origin: String
    let schoolTitle: String
    let domain: MasterSubjectDomain
    let philosophy: String
    let shootingTip: String
    let baseRule: CompositionRule
    let overlayGeometry: MasterOverlayGeometry
    let preferredAspectRatio: AspectRatioMode
    let tonePreset: MasterTonePreset
    let preferredAnchor: CGPoint?
    let triggerElementIDs: [String]
}

/// GS 观帧 v5.1 全域摄影美学引擎（Universal Photography Aesthetic Engine）
/// 融合全球摄影史共通的构图几何、负空间节奏、光影层次与千类场景语义，彻底去个人署名化。
enum MasterPhotographyLibrary {

    static let allMasters: [MasterStyle] = [
        // MARK: - 1. 山岳风光（Mountain）
        MasterStyle(
            id: "ansel_adams",
            name: "三层纵深",
            origin: "全域美学",
            schoolTitle: "三层纵深·大画幅山岳",
            domain: .mountain,
            philosophy: "前景岩石锚定、中景山脊起伏、远景云天高光克制，以大画幅空间层次定格山河秩序。",
            shootingTip: "下层找前景锚点，中层压实山脊，保留高光云层细节",
            baseRule: .leadingLines,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .full,
            tonePreset: .adamsNoir,
            preferredAnchor: CGPoint(x: 0.5, y: 0.45),
            triggerElementIDs: ["mountain", "snow_mountain", "canyon", "rock"]
        ),
        MasterStyle(
            id: "lang_jingshan",
            name: "东方留白",
            origin: "全域美学",
            schoolTitle: "三远留白·云雾山水",
            domain: .mountain,
            philosophy: "大片天空与云雾留白，群峰轻落画面下三分之一，营造松弛悠远的呼吸感。",
            shootingTip: "山峰压低至下三分线，上方留足云雾呼吸空间",
            baseRule: .negativeSpace,
            overlayGeometry: .horizonSplit(ratio: 0.66, upperLabel: "云天留白 2/3", lowerLabel: "山峦意境 1/3"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .inkWash,
            preferredAnchor: CGPoint(x: 0.62, y: 0.66),
            triggerElementIDs: ["fog", "cloud", "mountain", "snow_mountain", "tree"]
        ),
        MasterStyle(
            id: "max_rive",
            name: "史诗引导",
            origin: "全域美学",
            schoolTitle: "广角透视·前景引导",
            domain: .mountain,
            philosophy: "低机位贴近溪流、山脊或道路，借强烈透视引导线把视线推向远方主峰。",
            shootingTip: "切 0.5x 低机位，让前景线条从底角汇向远方主峰",
            baseRule: .leadingLines,
            overlayGeometry: .standard(.leadingLines),
            preferredAspectRatio: .cinema235,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.5, y: 0.38),
            triggerElementIDs: ["mountain", "valley", "leading", "waterfall"]
        ),

        // MARK: - 2. 水与海（Water & Sea）
        MasterStyle(
            id: "hiroshi_sugimoto",
            name: "极简中分",
            origin: "全域美学",
            schoolTitle: "极简海景·绝对中分",
            domain: .waterSea,
            philosophy: "海平线严丝合缝切割画面正中 50%，天空与水面 1:1 绝对均衡，摒弃杂物只留时间。",
            shootingTip: "保持 0° 水平，将海平线压在正中 50% 基准线",
            baseRule: .symmetry,
            overlayGeometry: .horizonSplit(ratio: 0.50, upperLabel: "天 50%", lowerLabel: "水 50%"),
            preferredAspectRatio: .full,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.5, y: 0.5),
            triggerElementIDs: ["sea", "lake", "water"]
        ),
        MasterStyle(
            id: "michael_kenna",
            name: "静谧留白",
            origin: "全域美学",
            schoolTitle: "孤寂水面·诗意负空间",
            domain: .waterSea,
            philosophy: "于静谧水面或晨雾中寻找孤立主体，以大面积平静留白谱写视觉俳句。",
            shootingTip: "将水面孤立主体置入黄金点，四周留出大片平静水面",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .kennaMist,
            preferredAnchor: CGPoint(x: 0.34, y: 0.62),
            triggerElementIDs: ["lake", "fog", "boat", "water"]
        ),
        MasterStyle(
            id: "peter_lik",
            name: "黄金螺旋",
            origin: "全域美学",
            schoolTitle: "黄金螺旋·海岸浪线",
            domain: .waterSea,
            philosophy: "顺着海岸曲线、浪花弧度或水流构建黄金螺旋，将视觉能量汇入远方交点。",
            shootingTip: "让岸线或浪花弧线沿黄金螺旋自然卷入视觉焦点",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .wide16x9,
            tonePreset: .coastalVivid,
            preferredAnchor: nil,
            triggerElementIDs: ["sea", "beach", "waterfall", "river"]
        ),

        // MARK: - 3. 天与云（Sky & Cloud）
        MasterStyle(
            id: "jmw_turner",
            name: "戏剧天幕",
            origin: "全域美学",
            schoolTitle: "低地平线·戏剧云海",
            domain: .skyCloud,
            philosophy: "将地平线大幅压低至画面底部 1/4，把近八成空间献给翻涌云海与霞光层次。",
            shootingTip: "把地面压至底线以下，让 3/4 画面完整呈现云霞层次",
            baseRule: .ruleOfThirds,
            overlayGeometry: .horizonSplit(ratio: 0.76, upperLabel: "戏剧天幕 3/4", lowerLabel: "大地剪影 1/4"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .turnerGold,
            preferredAnchor: CGPoint(x: 0.5, y: 0.35),
            triggerElementIDs: ["sunset", "cloud", "sky", "sunlight"]
        ),
        MasterStyle(
            id: "alfred_stieglitz",
            name: "纯净云幕",
            origin: "全域美学",
            schoolTitle: "仰拍天幕·云朵抽象",
            domain: .skyCloud,
            philosophy: "舍弃地面杂物，将镜头直接仰向天空，把云朵明暗与形态当作纯粹抽象画。",
            shootingTip: "大胆仰拍避开杂物，让主云团落入螺旋视觉焦点",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .full,
            tonePreset: .silverMinimal,
            preferredAnchor: nil,
            triggerElementIDs: ["cloud", "sky"]
        ),
        MasterStyle(
            id: "makoto_shinkai",
            name: "晴空光影",
            origin: "全域美学",
            schoolTitle: "通透晴空·高光云层",
            domain: .skyCloud,
            philosophy: "用低角度轻带建筑屋檐或树梢作前景剪影，衬托立体通透的蓝天与积云。",
            shootingTip: "下方带一点建筑或树梢剪影，上方留足通透云层",
            baseRule: .ruleOfThirds,
            overlayGeometry: .horizonSplit(ratio: 0.72, upperLabel: "通透晴空", lowerLabel: "剪影锚点"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .shinkaiSky,
            preferredAnchor: CGPoint(x: 0.5, y: 0.34),
            triggerElementIDs: ["sky", "cloud", "sunlight", "architecture"]
        ),

        // MARK: - 4. 情绪人像（Portrait）
        MasterStyle(
            id: "rinko_kawauchi",
            name: "空气人像",
            origin: "全域美学",
            schoolTitle: "视线留白·空气感人像",
            domain: .portrait,
            philosophy: "顺着人物视线方向留出大片通透负空间，用轻盈光感记录细腻呼吸与情绪。",
            shootingTip: "人物眼睛入上三分点，顺着视线方向留足呼吸留白",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: nil,
            triggerElementIDs: ["person", "face", "flower", "sunlight"]
        ),
        MasterStyle(
            id: "rembrandt_vermeer",
            name: "古典肖像",
            origin: "全域美学",
            schoolTitle: "侧光雕塑·黄金肖像",
            domain: .portrait,
            philosophy: "以自然侧光勾勒人物面部明暗过渡，眼神严密落于上三分交叉点，质感克制沉静。",
            shootingTip: "面向窗户或侧光源，让眼神稳定落于上三分视觉焦点",
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .full,
            tonePreset: .warmFilm,
            preferredAnchor: CGPoint(x: 0.5, y: 0.34),
            triggerElementIDs: ["person", "face"]
        ),
        MasterStyle(
            id: "annie_leibovitz",
            name: "环境人像",
            origin: "全域美学",
            schoolTitle: "电影叙事·环境人像",
            domain: .portrait,
            philosophy: "让人物与宏大环境形成对话，用宽广景别交待空间故事，避免大头照式紧绷。",
            shootingTip: "稍退一步带入环境纵深，让人物稳居三分线叙事位",
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .wide16x9,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: nil,
            triggerElementIDs: ["person", "mountain", "sea", "architecture"]
        ),

        // MARK: - 5. 纪实街拍（Street）
        MasterStyle(
            id: "cartier_bresson",
            name: "决定瞬间",
            origin: "全域美学",
            schoolTitle: "黄金螺旋·纪实瞬间",
            domain: .street,
            philosophy: "以建筑几何与光影为舞台，静候人物走入黄金螺旋焦点的那一刻按下快门。",
            shootingTip: "先稳住街道几何框架，静候主体步入黄金螺旋焦点",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .leica3x2,
            tonePreset: .adamsNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["street", "person", "vehicle", "bridge"]
        ),
        MasterStyle(
            id: "fan_ho",
            name: "戏剧光影",
            origin: "全域美学",
            schoolTitle: "斜切光束·暗部框景",
            domain: .street,
            philosophy: "借建筑阴影、门廊或斜射阳光切割画面，让孤立剪影步入高光窄带，张力十足。",
            shootingTip: "利用暗部建筑或门框压边，让主体落入斜射高光区",
            baseRule: .frameInFrame,
            overlayGeometry: .dynamicDiagonalSlash,
            preferredAspectRatio: .square1x1,
            tonePreset: .fanHoNoir,
            preferredAnchor: CGPoint(x: 0.38, y: 0.62),
            triggerElementIDs: ["street", "person", "architecture", "sunlight"]
        ),
        MasterStyle(
            id: "saul_leiter",
            name: "霓虹纵深",
            origin: "全域美学",
            schoolTitle: "前景遮挡·城市多层纵深",
            domain: .street,
            philosophy: "善用玻璃倒影、车窗或街角遮挡作虚化前景，在层次叠加中捕捉克制的都市色彩。",
            shootingTip: "侧身找玻璃或街角虚化前景，营造三层电影纵深",
            baseRule: .frameInFrame,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .xpan65x24,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: CGPoint(x: 0.62, y: 0.45),
            triggerElementIDs: ["night", "neon", "street", "vehicle"]
        ),

        // MARK: - 6. 生态萌宠（Animal）
        MasterStyle(
            id: "mitsuaki_iwago",
            name: "平视灵动",
            origin: "全域美学",
            schoolTitle: "齐眼平视·萌宠纪实",
            domain: .animal,
            philosophy: "蹲低机位与小动物眼神完全齐平，让视线水平延展，赋予生灵平等鲜活的灵魂感。",
            shootingTip: "放低手机与宠物眼神齐平，留出它张望方向的空间",
            baseRule: .ruleOfThirds,
            overlayGeometry: .eyeLevelBand(y: 0.42),
            preferredAspectRatio: .full,
            tonePreset: .kodachrome,
            preferredAnchor: CGPoint(x: 0.5, y: 0.42),
            triggerElementIDs: ["cat", "dog", "pet", "animal"]
        ),
        MasterStyle(
            id: "nick_brandt",
            name: "旷野留白",
            origin: "全域美学",
            schoolTitle: "庄严逆光·生态肖像",
            domain: .animal,
            philosophy: "以干净背景与柔和逆光勾勒生灵轮廓，留出旷野空间感，呈现克制而庄重的氛围。",
            shootingTip: "避开杂乱背景，用简洁背景和侧逆光突出主体轮廓",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .wide16x9,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.38, y: 0.50),
            triggerElementIDs: ["animal", "bird", "wildlife"]
        ),
        MasterStyle(
            id: "frans_lanting",
            name: "生态螺旋",
            origin: "全域美学",
            schoolTitle: "动态螺旋·自然生灵",
            domain: .animal,
            philosophy: "顺着动物奔跑、栖息或回眸的肢体弧线构建黄金螺旋，让画面充满自然生命力。",
            shootingTip: "把动物眼睛或头部锚定在黄金焦点，留出运动方向空间",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .leica3x2,
            tonePreset: .kodachrome,
            preferredAnchor: nil,
            triggerElementIDs: ["animal", "bird", "wildlife", "cat", "dog"]
        ),

        // MARK: - 7. 静物器物（Still Life）
        MasterStyle(
            id: "giorgio_morandi",
            name: "黄金三角",
            origin: "全域美学",
            schoolTitle: "黄金三角·静物秩序",
            domain: .stillLife,
            philosophy: "以柔和自然光勾勒器物轮廓，让主次物体构成稳固的黄金三角关系，静谧耐看。",
            shootingTip: "将核心器物置于三角重心，清理画面边缘杂物干扰",
            baseRule: .ruleOfThirds,
            overlayGeometry: .goldenTriangle,
            preferredAspectRatio: .full,
            tonePreset: .morandiMuted,
            preferredAnchor: CGPoint(x: 0.5, y: 0.56),
            triggerElementIDs: ["food", "coffee", "flower", "object"]
        ),
        MasterStyle(
            id: "irving_penn",
            name: "极简静物",
            origin: "全域美学",
            schoolTitle: "纯净留白·现代静物",
            domain: .stillLife,
            philosophy: "剥离一切多余装饰，用干净背景与精准光线放大物体本身的材质肌理与形体雕塑感。",
            shootingTip: "主体居中或居黄金点，保持四周背景极度干净",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .square1x1,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.5, y: 0.50),
            triggerElementIDs: ["object", "flower", "food", "coffee"]
        ),
        MasterStyle(
            id: "swiss_flatlay",
            name: "平面俯拍",
            origin: "全域美学",
            schoolTitle: "垂直俯拍·几何桌面",
            domain: .stillLife,
            philosophy: "镜头垂直向下 90° 严密对准双十字靶心，让桌面器物与餐盘呈现出精准的平面几何美感。",
            shootingTip: "保持手机完全水平俯拍，对准中央十字靶心",
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .square1x1,
            tonePreset: .natural,
            preferredAnchor: CGPoint(x: 0.5, y: 0.50),
            triggerElementIDs: ["food", "coffee", "object"]
        ),

        // MARK: - 8. 建筑空间（Architecture）
        MasterStyle(
            id: "wes_anderson",
            name: "中轴对称",
            origin: "全域美学",
            schoolTitle: "绝对中轴·几何对称",
            domain: .architecture,
            philosophy: "正面平视对准建筑正中轴线，左右严丝合缝镜像平衡，呈现强烈的仪式感与空间秩序。",
            shootingTip: "正对建筑中轴，保持 0° 水平并让主体落于中心十字",
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .wide16x9,
            tonePreset: .wesPastel,
            preferredAnchor: CGPoint(x: 0.5, y: 0.50),
            triggerElementIDs: ["landmark", "architecture"]
        ),
        MasterStyle(
            id: "andreas_gursky",
            name: "秩序网格",
            origin: "全域美学",
            schoolTitle: "平行网格·现代建筑",
            domain: .architecture,
            philosophy: "以冷静克制的视角捕捉建筑立面、窗格与重复线条，让横竖结构严格横平竖直。",
            shootingTip: "让建筑纵横线条贴合秩序网格，消除画面歪斜透视",
            baseRule: .leadingLines,
            overlayGeometry: .architecturalGrid,
            preferredAspectRatio: .wide16x9,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.5, y: 0.50),
            triggerElementIDs: ["architecture", "landmark", "street", "night", "neon"]
        ),
        MasterStyle(
            id: "mies_geometric",
            name: "仰拍对角",
            origin: "全域美学",
            schoolTitle: "对角线切割·建筑天际",
            domain: .architecture,
            philosophy: "低角度仰拍让建筑棱角沿对角线凌厉刺入天空，用强对比几何块面构筑视觉张力。",
            shootingTip: "贴近建筑底部仰拍，让建筑边缘沿对角线切割天空",
            baseRule: .diagonal,
            overlayGeometry: .standard(.diagonal),
            preferredAspectRatio: .full,
            tonePreset: .adamsNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["architecture", "sky", "landmark"]
        )
    ]

    static let defaultMaster: MasterStyle = allMasters[12] // 默认：决定瞬间（黄金螺旋）

    static func master(by id: String) -> MasterStyle? {
        allMasters.first { $0.id == id }
    }

    static func masters(in domain: MasterSubjectDomain) -> [MasterStyle] {
        allMasters.filter { $0.domain == domain }
    }

    /// GS 全域美学大脑核心路由：融合实时主体、语义、千类场景模型（AestheticSceneNet）、视线、门窗框景、光影与姿态，无声调度最优构图语法
    static func matchBestMaster(
        scene: SceneCategory,
        elements: [SemanticTag],
        gaze: GazeDirection,
        frameBox: CGRect?,
        lighting: LightingDiagnosis,
        isTopDown: Bool,
        aestheticDiagnosis: AestheticSceneDiagnosis = .empty
    ) -> MasterStyle {
        let ids = Set(elements.map(\.id))
        let groups = Set(elements.map(\.group))
        let sceneLUT = aestheticDiagnosis.topConfidence > 0.28 ? aestheticDiagnosis.recommendedLUTID : ""

        // 1. 垂直俯拍桌面/静物 → 平面俯拍
        if isTopDown {
            return master(by: "swiss_flatlay") ?? defaultMaster
        }

        // 2. 生态萌宠优先
        if scene == .pet || groups.contains(.animal) || sceneLUT == "kodak_ektar_100" {
            if ids.contains("cat") || ids.contains("dog") || ids.contains("pet") {
                return master(by: "mitsuaki_iwago") ?? defaultMaster
            }
            if lighting.isBacklit || lighting.backgroundCleanliness > 0.65 {
                return master(by: "nick_brandt") ?? defaultMaster
            }
            return master(by: "frans_lanting") ?? defaultMaster
        }

        // 3. 情绪人像 / 街拍人物
        if scene == .portrait {
            if frameBox != nil || lighting.isBacklit {
                return master(by: "fan_ho") ?? defaultMaster
            }
            if gaze != .none || lighting.backgroundCleanliness > 0.68 {
                return master(by: "rinko_kawauchi") ?? defaultMaster
            }
            if groups.contains(.urban) || ids.contains("street") {
                return master(by: "cartier_bresson") ?? defaultMaster
            }
            if groups.contains(.mountain) || groups.contains(.water) {
                return master(by: "annie_leibovitz") ?? defaultMaster
            }
            return master(by: "rembrandt_vermeer") ?? defaultMaster
        }

        // 4. 山岳风光
        if groups.contains(.mountain) || ids.contains("mountain") || ids.contains("snow_mountain") || sceneLUT == "nordic_epic" {
            if ids.contains("fog") || ids.contains("cloud") {
                return master(by: "lang_jingshan") ?? defaultMaster
            }
            if ids.contains("leading") || ids.contains("waterfall") || ids.contains("valley") {
                return master(by: "max_rive") ?? defaultMaster
            }
            return master(by: "ansel_adams") ?? defaultMaster
        }

        // 5. 水与海
        if groups.contains(.water) || ids.contains("sea") || ids.contains("lake") || ids.contains("river") || sceneLUT == "coastal_vivid" {
            if ids.contains("sea") && lighting.backgroundCleanliness > 0.58 {
                return master(by: "hiroshi_sugimoto") ?? defaultMaster
            }
            if ids.contains("fog") || ids.contains("lake") {
                return master(by: "michael_kenna") ?? defaultMaster
            }
            return master(by: "peter_lik") ?? defaultMaster
        }

        // 6. 天与云
        if groups.contains(.sky) || groups.contains(.cloudFog) || ids.contains("sunset") {
            if ids.contains("sunset") || ids.contains("sunlight") {
                return master(by: "jmw_turner") ?? defaultMaster
            }
            if ids.contains("sky") && ids.contains("cloud") {
                return master(by: "makoto_shinkai") ?? defaultMaster
            }
            return master(by: "alfred_stieglitz") ?? defaultMaster
        }

        // 7. 纪实街拍 / 夜景 / 框景
        if frameBox != nil {
            return master(by: "fan_ho") ?? defaultMaster
        }
        if scene == .night || ids.contains("neon") || ids.contains("night") || sceneLUT == "cinestill_800t" {
            return master(by: "saul_leiter") ?? defaultMaster
        }
        if ids.contains("street") || ids.contains("bridge") || ids.contains("vehicle") {
            return master(by: "cartier_bresson") ?? defaultMaster
        }

        // 8. 建筑空间
        if scene == .architecture || groups.contains(.urban) || sceneLUT == "leica_chrome" {
            if ids.contains("landmark") {
                return master(by: "wes_anderson") ?? defaultMaster
            }
            if ids.contains("sky") {
                return master(by: "mies_geometric") ?? defaultMaster
            }
            return master(by: "andreas_gursky") ?? defaultMaster
        }

        // 9. 静物 / 美食 / 花卉
        if scene == .stillLife || groups.contains(.food) || groups.contains(.object) || ids.contains("flower") || sceneLUT == "kodak_portra_400" || sceneLUT == "fuji_pro_400h" {
            if lighting.backgroundCleanliness > 0.70 {
                return master(by: "irving_penn") ?? defaultMaster
            }
            return master(by: "giorgio_morandi") ?? defaultMaster
        }

        // 默认回退：黄金螺旋（决定瞬间）
        return defaultMaster
    }
}
