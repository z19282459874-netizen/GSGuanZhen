import CoreGraphics
import Foundation

/// 8 大世界摄影大师拍摄题材领域
enum MasterSubjectDomain: String, CaseIterable, Identifiable {
    case mountain = "拍山"
    case waterSea = "水与海"
    case skyCloud = "天与云"
    case portrait = "拍人像"
    case street = "街拍人文"
    case animal = "拍动物"
    case stillLife = "物体静物"
    case architecture = "拍建筑"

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

/// 大师专属影调预设（同时驱动 60fps 预览氛围与成片 CoreImage 渲染）
enum MasterTonePreset: String, CaseIterable, Identifiable, Equatable {
    case natural = "原片自然"
    case adamsNoir = "亚当斯黑白"
    case fanHoNoir = "何藩戏剧黑白"
    case silverMinimal = "银盐极简灰"
    case inkWash = "东方水墨青"
    case japaneseAiry = "日系空气感"
    case kodachrome = "柯达暖胶片"
    case warmFilm = "古典油画暖"
    case turnerGold = "透纳霞光金"
    case shinkaiSky = "晴空动漫蓝"
    case coastalVivid = "海岸蔚蓝"
    case nordicEpic = "北欧史诗冷"
    case kennaMist = "迷雾静谧冷"
    case cinematicTealOrange = "电影青橙"
    case morandiMuted = "莫兰迪低饱和"
    case wesPastel = "韦斯粉彩"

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

/// 大师专属取景器矢量几何骨架
enum MasterOverlayGeometry: Equatable {
    case standard(CompositionRule)
    /// 定制地平线分割（如杉本博司 0.50 中分、透纳 0.76 低地平线大天空、郎静山 0.66 下三分山水大留白）
    case horizonSplit(ratio: CGFloat, upperLabel: String, lowerLabel: String)
    /// 莫兰迪 / 古典静物黄金三角稳定构图
    case goldenTriangle
    /// 何藩戏剧光影斜切与暗部框景
    case dynamicDiagonalSlash
    /// 韦斯·安德森绝对中轴强迫症对称（双轴+中心十字靶心）
    case centerAxisStrict
    /// 安塞尔·亚当斯 / 索尔·莱特三层纵深（前景锚点 - 中景主体 - 远景天空）
    case layeredForeground
    /// 岩合光昭 / 国家地理动物齐眼平视水平带
    case eyeLevelBand(y: CGFloat)
    /// 格尔斯基 / 包豪斯建筑平行秩序网格
    case architecturalGrid
}

/// 单条世界摄影大师风格定义
struct MasterStyle: Identifiable, Equatable {
    let id: String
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

/// 世界各国摄影大师构图与影调知识库（24 位代表大师，覆盖 8 大全题材）
enum MasterPhotographyLibrary {

    static let allMasters: [MasterStyle] = [
        // MARK: - 1. 拍山（Mountain）
        MasterStyle(
            id: "ansel_adams",
            name: "安塞尔·亚当斯",
            origin: "美国",
            schoolTitle: "区域曝光·三层纵深山岳",
            domain: .mountain,
            philosophy: "前景岩石锚定、中景山脊起伏、远景云天高光不过曝，以大画幅庄严感定格山河永恒。",
            shootingTip: "亚当斯法：下层找前景锚石，中层压山脊，守住高光云层细节",
            baseRule: .leadingLines,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .full,
            tonePreset: .adamsNoir,
            preferredAnchor: CGPoint(x: 0.5, y: 0.45),
            triggerElementIDs: ["mountain", "snow_mountain", "canyon", "rock"]
        ),
        MasterStyle(
            id: "lang_jingshan",
            name: "郎静山",
            origin: "中国",
            schoolTitle: "东方水墨·三远留白",
            domain: .mountain,
            philosophy: "取法中国山水画高远、平远、深远意境，大片天空与云雾留白，群峰轻落画面下三分之一。",
            shootingTip: "郎静山法：山峰压低至下三分线，上方留足云雾水墨呼吸感",
            baseRule: .negativeSpace,
            overlayGeometry: .horizonSplit(ratio: 0.66, upperLabel: "云天留白 2/3", lowerLabel: "山峦意境 1/3"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .inkWash,
            preferredAnchor: CGPoint(x: 0.62, y: 0.66),
            triggerElementIDs: ["fog", "cloud", "mountain", "snow_mountain", "tree"]
        ),
        MasterStyle(
            id: "max_rive",
            name: "马克斯·里夫",
            origin: "荷兰/北欧",
            schoolTitle: "史诗广角·前景引导冲锋",
            domain: .mountain,
            philosophy: "用超广角低机位贴近溪流、山脊或公路，借强烈透视引导线把视线推向远方主峰。",
            shootingTip: "史诗风光法：切 0.5x 低机位，让前景线条从底角冲向主峰",
            baseRule: .leadingLines,
            overlayGeometry: .standard(.leadingLines),
            preferredAspectRatio: .cinema235,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.5, y: 0.38),
            triggerElementIDs: ["mountain", "valley", "leading", "waterfall"]
        ),

        // MARK: - 2. 拍水与海（Water & Sea）
        MasterStyle(
            id: "hiroshi_sugimoto",
            name: "杉本博司",
            origin: "日本",
            schoolTitle: "极简海景·绝对中分禅意",
            domain: .waterSea,
            philosophy: "海平线严丝合缝切割画面正中 50%，天空与大海 1:1 绝对对称，摒弃一切杂物只留时间。",
            shootingTip: "杉本博司法：死锁 0° 水平，将海平线压在正中 50% 虚线",
            baseRule: .symmetry,
            overlayGeometry: .horizonSplit(ratio: 0.50, upperLabel: "天 50%", lowerLabel: "海 50%"),
            preferredAspectRatio: .full,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.5, y: 0.5),
            triggerElementIDs: ["sea", "lake", "water"]
        ),
        MasterStyle(
            id: "michael_kenna",
            name: "迈克尔·肯纳",
            origin: "英国",
            schoolTitle: "孤寂水面·极简诗意留白",
            domain: .waterSea,
            philosophy: "于静谧水面或晨雾中寻找孤立的木桩、孤舟或小岛，以大面积平静留白谱写视觉俳句。",
            shootingTip: "肯纳法：锁定水面孤立主体居黄金角，四周留出大片平静水面",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .KennaMistCompat,
            preferredAnchor: CGPoint(x: 0.34, y: 0.62),
            triggerElementIDs: ["lake", "fog", "boat", "water"]
        ),
        MasterStyle(
            id: "peter_lik",
            name: "彼得·里克",
            origin: "澳大利亚",
            schoolTitle: "黄金螺旋·海岸礁石浪花",
            domain: .waterSea,
            philosophy: "顺着海岸曲线、浪花弧度或瀑布水流构建黄金螺旋，将视觉能量汇入远方海天交点。",
            shootingTip: "海岸螺旋法：让浪花弧线或岸线沿黄金螺旋卷入主礁石",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .wide16x9,
            tonePreset: .coastalVivid,
            preferredAnchor: nil,
            triggerElementIDs: ["sea", "beach", "waterfall", "river"]
        ),

        // MARK: - 3. 拍天与云（Sky & Cloud）
        MasterStyle(
            id: "jmw_turner",
            name: "J.M.W. 透纳",
            origin: "英国",
            schoolTitle: "戏剧云天·低地平线光幕",
            domain: .skyCloud,
            philosophy: "将地平线大幅压低至画面底部 1/4，把近八成空间献给翻涌云海、霞光与耶稣光。",
            shootingTip: "透纳法：把地面压至底线以下，让 3/4 画面完全呈现云霞层次",
            baseRule: .ruleOfThirds,
            overlayGeometry: .horizonSplit(ratio: 0.76, upperLabel: "戏剧天幕 3/4", lowerLabel: "大地剪影 1/4"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .turnerGold,
            preferredAnchor: CGPoint(x: 0.5, y: 0.35),
            triggerElementIDs: ["sunset", "cloud", "sky", "sunlight"]
        ),
        MasterStyle(
            id: "alfred_stieglitz",
            name: "斯蒂格利茨",
            origin: "美国",
            schoolTitle: "云朵等价物·纯粹天幕",
            domain: .skyCloud,
            philosophy: "彻底舍弃地面参照物，将镜头直接仰向天空，把云朵的明暗与形态当作情绪抽象画。",
            shootingTip: "等价物法：大胆仰拍去掉地面杂物，让云团主峰落入螺旋焦点",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .full,
            tonePreset: .silverMinimal,
            preferredAnchor: nil,
            triggerElementIDs: ["cloud", "sky"]
        ),
        MasterStyle(
            id: "makoto_shinkai",
            name: "新海诚流派",
            origin: "日本",
            schoolTitle: "晴空云塔·通透动漫光感",
            domain: .skyCloud,
            philosophy: "低角度仰拍高耸积云与电线/屋檐剪影，清透蔚蓝与明艳光斑交织出青春电影感。",
            shootingTip: "晴空动漫法：下边缘带一点屋檐或树梢剪影，上方留大片蓝天云塔",
            baseRule: .diagonal,
            overlayGeometry: .horizonSplit(ratio: 0.72, upperLabel: "晴空积云", lowerLabel: "地景剪影"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .shinkaiSky,
            preferredAnchor: CGPoint(x: 0.5, y: 0.38),
            triggerElementIDs: ["sky", "cloud", "sunlight"]
        ),

        // MARK: - 4. 拍人像（Portrait）
        MasterStyle(
            id: "rembrandt_vermeer",
            name: "伦勃朗 · 维米尔",
            origin: "荷兰",
            schoolTitle: "古典黄金眼位·侧逆光肖像",
            domain: .portrait,
            philosophy: "让柔和窗光从侧方勾勒脸庞明暗过渡，眼睛精准落于上三分黄金交点，眼神方向留出呼吸。",
            shootingTip: "古典肖像法：让人物脸微侧受光，眼睛精准压在上三分黄金点",
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .full,
            tonePreset: .warmFilm,
            preferredAnchor: nil,
            triggerElementIDs: ["person"]
        ),
        MasterStyle(
            id: "rinko_kawauchi",
            name: "川内伦子 · 滨田英明",
            origin: "日本",
            schoolTitle: "日系空气感·松弛留白",
            domain: .portrait,
            philosophy: "不过度塞满画面，在清透柔光里把人物轻轻放于视线反侧，留出大量干净空气与微风感。",
            shootingTip: "日系空气法：人物放黄金偏侧，面向留白区，轻盈不过度裁切",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: nil,
            triggerElementIDs: ["person", "flower", "sakura", "sky"]
        ),
        MasterStyle(
            id: "annie_leibovitz",
            name: "安妮·莱博维茨",
            origin: "美国",
            schoolTitle: "环境肖像·电影级叙事",
            domain: .portrait,
            philosophy: "退后一步让人与身处的空间平等对话，以 2.35:1 电影画幅和环境细节讲出人物故事。",
            shootingTip: "环境肖像法：略退一步带出环境纵深，人物落入黄金螺旋叙事点",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .cinema235,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: nil,
            triggerElementIDs: ["person", "architecture", "landscape"]
        ),

        // MARK: - 5. 拍街拍与人文（Street）
        MasterStyle(
            id: "fan_ho",
            name: "何藩",
            origin: "中国香港",
            schoolTitle: "戏剧光影斜切·画中框景",
            domain: .street,
            philosophy: "善用斜射阳光切割几何暗影，借门框、廊柱或楼梯做框中框，静待孤立行人步入高光点。",
            shootingTip: "何藩法：找斜切光影与暗部门框，等主体走进亮部几何交点",
            baseRule: .frameInFrame,
            overlayGeometry: .dynamicDiagonalSlash,
            preferredAspectRatio: .full,
            tonePreset: .fanHoNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["street", "sunlight", "architecture", "person", "bridge"]
        ),
        MasterStyle(
            id: "cartier_bresson",
            name: "布列松",
            origin: "法国",
            schoolTitle: "决定性瞬间·黄金螺旋几何",
            domain: .street,
            philosophy: "在现实流动的几何骨架中预判黄金螺线交点，当人物姿态与背景线条呼应的一瞬果断按快门。",
            shootingTip: "布列松法：先构好背景几何线条，等主体步入螺旋焦点瞬间抓拍",
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .full,
            tonePreset: .adamsNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["street", "person", "vehicle", "bridge"]
        ),
        MasterStyle(
            id: "saul_leiter",
            name: "索尔·莱特",
            origin: "美国",
            schoolTitle: "前景遮挡层叠·色彩诗意",
            domain: .street,
            philosophy: "主动利用玻璃、雨滴、墙壁或物体边缘遮挡画面一侧作为前景，主体藏于缝隙中更显神秘。",
            shootingTip: "索尔·莱特法：靠近窗框/柱子做前景遮挡，从缝隙中捕捉主体",
            baseRule: .frameInFrame,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .full,
            tonePreset: .kodachrome,
            preferredAnchor: nil,
            triggerElementIDs: ["street", "neon", "night", "vehicle", "person"]
        ),

        // MARK: - 6. 拍动物与萌宠（Animal）
        MasterStyle(
            id: "mitsuaki_iwago",
            name: "岩合光昭",
            origin: "日本",
            schoolTitle: "贴地平视·猫狗温情视界",
            domain: .animal,
            philosophy: "放低手机到与猫狗眼睛完全齐平的高度，告别居高临下俯拍，以平等视角捕捉灵动神态。",
            shootingTip: "岩合光昭法：蹲下放低机位与宠物齐眼平视，脸朝向留出呼吸区",
            baseRule: .negativeSpace,
            overlayGeometry: .eyeLevelBand(y: 0.42),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: nil,
            triggerElementIDs: ["cat", "dog", "pet"]
        ),
        MasterStyle(
            id: "nick_brandt",
            name: "尼克·布兰特",
            origin: "英国",
            schoolTitle: "荒野尊严肖像·史诗平视",
            domain: .animal,
            philosophy: "以雕像般的庄严平视拍摄动物，结合辽阔天空与克制黑白反差，赋予生灵史诗级气场。",
            shootingTip: "布兰特法：低机位平视动物头部入黄金点，奔跑/朝向留足空间",
            baseRule: .goldenSpiral,
            overlayGeometry: .eyeLevelBand(y: 0.38),
            preferredAspectRatio: .wide16x9,
            tonePreset: .fanHoNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["bird", "wildlife", "pet", "dog", "cat"]
        ),
        MasterStyle(
            id: "frans_lanting",
            name: "弗兰斯·兰廷",
            origin: "荷兰/国家地理",
            schoolTitle: "生态眼神焦点·自然共生",
            domain: .animal,
            philosophy: "以眼神为绝对焦点，带入草木、水面或栖息地前景，呈现生机勃勃的国家地理自然张力。",
            shootingTip: "国家地理法：切 2x 聚焦动物眼神，前景带入少量草木增加层次",
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .wide16x9,
            tonePreset: .coastalVivid,
            preferredAnchor: nil,
            triggerElementIDs: ["bird", "wildlife", "pet", "flower"]
        ),

        // MARK: - 7. 拍物体与静物（Still Life）
        MasterStyle(
            id: "giorgio_morandi",
            name: "乔治·莫兰迪",
            origin: "意大利",
            schoolTitle: "黄金三角·静物极简秩序",
            domain: .stillLife,
            philosophy: "将器物、杯盏或花卉排布成稳固的黄金三角形，边缘零杂物，以柔和低饱和色调沉淀静谧。",
            shootingTip: "莫兰迪法：把物体重心稳放于黄金三角内，清空四周杂物边缘",
            baseRule: .ruleOfThirds,
            overlayGeometry: .goldenTriangle,
            preferredAspectRatio: .full,
            tonePreset: .morandiMuted,
            preferredAnchor: CGPoint(x: 0.5, y: 0.54),
            triggerElementIDs: ["coffee", "food", "dessert", "flower", "book", "device", "instrument"]
        ),
        MasterStyle(
            id: "irving_penn",
            name: "欧文·佩恩",
            origin: "美国",
            schoolTitle: "极简负空间·静物雕塑感",
            domain: .stillLife,
            philosophy: "剥离一切多余背景，让单一物体在极简空间中像雕塑般矗立，用纯净光影刻画材质纹理。",
            shootingTip: "欧文·佩恩法：寻找纯色背景，物体偏黄金侧留出大片负空间",
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .warmFilm,
            preferredAnchor: nil,
            triggerElementIDs: ["flower", "coffee", "device", "book", "food"]
        ),
        MasterStyle(
            id: "swiss_flatlay",
            name: "瑞士极简俯拍派",
            origin: "瑞士/现代",
            schoolTitle: "90° 垂直阵列·桌面美学",
            domain: .stillLife,
            philosophy: "机身绝对垂直于桌面，让餐盘、咖啡与器物呈几何秩序排列，干净利落富有杂志排版感。",
            shootingTip: "杂志俯拍法：手机纯平朝下对齐双十字，主体居中或对角陈列",
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .full,
            tonePreset: .natural,
            preferredAnchor: CGPoint(x: 0.5, y: 0.5),
            triggerElementIDs: ["food", "coffee", "dessert", "book", "device"]
        ),

        // MARK: - 8. 拍建筑与空间（Architecture）
        MasterStyle(
            id: "wes_anderson",
            name: "韦斯·安德森",
            origin: "美国",
            schoolTitle: "强迫症中轴·绝对对称电影",
            domain: .architecture,
            philosophy: "水平与垂直双轴零误差校准，建筑立面或人物死锁几何正中心，配以梦幻粉彩与宽银幕构图。",
            shootingTip: "韦斯·安德森法：站正中，死锁 0° 水平，将主体精准卡入正中靶心",
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .cinema235,
            tonePreset: .wesPastel,
            preferredAnchor: CGPoint(x: 0.5, y: 0.5),
            triggerElementIDs: ["landmark", "architecture", "bridge", "street"]
        ),
        MasterStyle(
            id: "andreas_gursky",
            name: "格尔斯基",
            origin: "德国",
            schoolTitle: "包豪斯秩序·平行建筑网格",
            domain: .architecture,
            philosophy: "以冷静克制的德味视角捕捉现代建筑立面、窗格与重复线条，让水平线与垂直线严格横平竖直。",
            shootingTip: "格尔斯基法：让建筑纵横线条严密贴合秩序网格，消除歪斜透视",
            baseRule: .leadingLines,
            overlayGeometry: .architecturalGrid,
            preferredAspectRatio: .wide16x9,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.5, y: 0.5),
            triggerElementIDs: ["architecture", "landmark", "street", "night", "neon"]
        ),
        MasterStyle(
            id: "mies_geometric",
            name: "极简几何仰拍派",
            origin: "德国/现代",
            schoolTitle: "对角线切割·建筑与天空",
            domain: .architecture,
            philosophy: "低角度仰拍让摩天楼棱角沿对角线凌厉刺入天空，用强对比几何块面构筑当代视觉张力。",
            shootingTip: "几何仰拍法：贴近建筑底部仰拍，让建筑屋脊紧贴对角线切割蓝天",
            baseRule: .diagonal,
            overlayGeometry: .standard(.diagonal),
            preferredAspectRatio: .full,
            tonePreset: .adamsNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["architecture", "sky", "landmark"]
        )
    ]

    static let defaultMaster: MasterStyle = allMasters[0]

    static func master(by id: String) -> MasterStyle? {
        allMasters.first { $0.id == id }
    }

    static func masters(in domain: MasterSubjectDomain) -> [MasterStyle] {
        allMasters.filter { $0.domain == domain }
    }

    /// AI 导演核心：根据实时画面元素、场景、视线、门窗框景、光影与俯拍姿态，自动匹配世界最契合的摄影大师
    static func matchBestMaster(
        scene: SceneCategory,
        elements: [SemanticTag],
        gaze: GazeDirection,
        frameBox: CGRect?,
        lighting: LightingDiagnosis,
        isTopDown: Bool
    ) -> MasterStyle {
        let ids = Set(elements.map(\.id))
        let groups = Set(elements.map(\.group))

        // 1. 俯拍桌面/美食 → 瑞士极简俯拍派
        if isTopDown {
            return master(by: "swiss_flatlay") ?? defaultMaster
        }

        // 2. 宠物/动物优先（VNRecognizeAnimalsRequest 或动物语义）
        if scene == .pet || groups.contains(.animal) {
            if ids.contains("cat") || ids.contains("dog") || ids.contains("pet") {
                return master(by: "mitsuaki_iwago") ?? defaultMaster
            }
            if lighting.isBacklit || lighting.backgroundCleanliness > 0.65 {
                return master(by: "nick_brandt") ?? defaultMaster
            }
            return master(by: "frans_lanting") ?? defaultMaster
        }

        // 3. 人像 / 街拍人物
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

        // 4. 拍山（含云雾水墨 / 史诗广角 / 宏伟山岳）
        if groups.contains(.mountain) || ids.contains("mountain") || ids.contains("snow_mountain") {
            if ids.contains("fog") || ids.contains("cloud") {
                return master(by: "lang_jingshan") ?? defaultMaster
            }
            if ids.contains("leading") || ids.contains("waterfall") || ids.contains("valley") {
                return master(by: "max_rive") ?? defaultMaster
            }
            return master(by: "ansel_adams") ?? defaultMaster
        }

        // 5. 拍水与海
        if groups.contains(.water) || ids.contains("sea") || ids.contains("lake") || ids.contains("river") {
            if ids.contains("sea") && lighting.backgroundCleanliness > 0.58 {
                return master(by: "hiroshi_sugimoto") ?? defaultMaster
            }
            if ids.contains("fog") || ids.contains("lake") {
                return master(by: "michael_kenna") ?? defaultMaster
            }
            return master(by: "peter_lik") ?? defaultMaster
        }

        // 6. 拍天与云
        if groups.contains(.sky) || groups.contains(.cloudFog) || ids.contains("sunset") {
            if ids.contains("sunset") || ids.contains("sunlight") {
                return master(by: "jmw_turner") ?? defaultMaster
            }
            if ids.contains("sky") && ids.contains("cloud") {
                return master(by: "makoto_shinkai") ?? defaultMaster
            }
            return master(by: "alfred_stieglitz") ?? defaultMaster
        }

        // 7. 街拍 / 夜景 / 框景
        if frameBox != nil {
            return master(by: "fan_ho") ?? defaultMaster
        }
        if scene == .night || ids.contains("neon") || ids.contains("night") {
            return master(by: "saul_leiter") ?? defaultMaster
        }
        if ids.contains("street") || ids.contains("bridge") || ids.contains("vehicle") {
            return master(by: "cartier_bresson") ?? defaultMaster
        }

        // 8. 建筑空间
        if scene == .architecture || groups.contains(.urban) {
            if ids.contains("landmark") {
                return master(by: "wes_anderson") ?? defaultMaster
            }
            if ids.contains("sky") {
                return master(by: "mies_geometric") ?? defaultMaster
            }
            return master(by: "andreas_gursky") ?? defaultMaster
        }

        // 9. 静物 / 美食 / 花卉 / 物体
        if scene == .stillLife || groups.contains(.food) || groups.contains(.object) || ids.contains("flower") {
            if lighting.backgroundCleanliness > 0.70 {
                return master(by: "irving_penn") ?? defaultMaster
            }
            return master(by: "giorgio_morandi") ?? defaultMaster
        }

        // 默认回退：布列松黄金螺旋
        return master(by: "cartier_bresson") ?? defaultMaster
    }
}

private extension MasterTonePreset {
    static var KennaMistCompat: MasterTonePreset { .kennaMist }
}
