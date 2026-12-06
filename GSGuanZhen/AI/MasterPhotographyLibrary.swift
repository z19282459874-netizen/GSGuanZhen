import CoreGraphics
import Foundation

/// 6 大核心拍摄风格分块（点进任意分块即可浏览该题材全套实拍模板指引）
enum MasterSubjectDomain: String, CaseIterable, Identifiable, Codable {
    case landscape = "风景"
    case portrait = "人像"
    case street = "街拍"
    case architecture = "建筑与夜景"
    case stillLife = "静物与美食"
    case animal = "生态与萌宠"

    var id: String { rawValue }

    var localizedTitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .landscape: return loc.t("风景", en: "Landscape", ja: "風景")
        case .portrait: return loc.t("人像", en: "Portrait", ja: "ポートレート")
        case .street: return loc.t("街拍", en: "Street", ja: "ストリート")
        case .architecture: return loc.t("建筑与夜景", en: "Architecture", ja: "建築・夜景")
        case .stillLife: return loc.t("静物与美食", en: "Still Life", ja: "静物・グルメ")
        case .animal: return loc.t("生态与萌宠", en: "Wildlife & Pets", ja: "動物・ペット")
        }
    }

    var localizedSubtitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .landscape: return loc.t("山川 · 水海 · 云霞 · 晨雾", en: "Peaks · Sea · Sky · Mist", ja: "山岳・海・雲海・朝霧")
        case .portrait: return loc.t("情绪 · 侧光 · 逆光 · 全身", en: "Mood · Sidelight · Backlit", ja: "情緒・サイド光・逆光・全身")
        case .street: return loc.t("瞬间 · 戏剧光影 · 霓虹 · 剪影", en: "Decisive · Light · Neon", ja: "瞬間・光影・ネオン・影")
        case .architecture: return loc.t("对称 · 几何 · 仰拍 · 蓝调夜景", en: "Symmetry · Geometry · Night", ja: "対称・幾何学・夜景")
        case .stillLife: return loc.t("俯拍 · 美食 · 器物 · 花卉", en: "Flatlay · Food · Botanical", ja: "俯瞰・料理・器・花")
        case .animal: return loc.t("齐眼 · 轮廓光 · 抓拍 · 虚化", en: "Eye-Level · Burst · Bokeh", ja: "目線・逆光・連写・ボケ")
        }
    }

    var symbolName: String {
        switch self {
        case .landscape: return "mountain.2.fill"
        case .portrait: return "person.crop.rectangle.fill"
        case .street: return "figure.walk"
        case .architecture: return "building.columns.fill"
        case .stillLife: return "cup.and.saucer.fill"
        case .animal: return "pawprint.fill"
        }
    }

    /// 卡片顶部柔和氛围色相（极低饱和度深银灰基底 + 微光，绝不大面积铺蓝）
    var ambientRGB: (Double, Double, Double) {
        switch self {
        case .landscape: return (0.48, 0.72, 0.90)
        case .portrait: return (0.82, 0.68, 0.62)
        case .street: return (0.56, 0.70, 0.86)
        case .architecture: return (0.54, 0.66, 0.84)
        case .stillLife: return (0.78, 0.72, 0.62)
        case .animal: return (0.64, 0.78, 0.72)
        }
    }
}

/// 模板画廊极简矢量示意缩略图类型（仅用于风格中心卡片预览，不在取景器绘制静态构图线）
enum TemplateDiagramKind: String, Equatable, Codable {
    case mountainLayers
    case mistyHorizonLow
    case leadingValley
    case centerHorizonSea
    case loneWaterSubject
    case dramaticSunsetSky
    case portraitGazeSpace
    case portraitSidelight
    case portraitEnvironment
    case portraitBacklitHalo
    case portraitFullBody
    case portraitDuo
    case streetDecisive
    case streetLightSlash
    case streetNeonDepth
    case streetFramePortal
    case streetMotionTrail
    case streetSilhouette
    case archSymmetry
    case archModernGrid
    case archLowAngleSky
    case archWaterReflect
    case archSpiralDepth
    case archCityNight
    case stillFlatlay
    case stillFoodAngle
    case stillMinimalObject
    case stillCoffeeBeam
    case stillBotanical
    case animalEyeLevel
    case animalBacklitFur
    case animalActionBurst
    case animalWildSpace
    case animalBokehFace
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

/// 内部 AI 空间布局评分模型（仅驱动后台 AI 地平线/重心数学解算，v8.1 起不再在取景器绘制静态构图线）
enum MasterOverlayGeometry: Equatable {
    case standard(CompositionRule)
    case horizonSplit(ratio: CGFloat, upperLabel: String, lowerLabel: String)
    case goldenTriangle
    case dynamicDiagonalSlash
    case centerAxisStrict
    case layeredForeground
    case eyeLevelBand(y: CGFloat)
    case architecturalGrid
}

/// 单条 GS 拍摄模板指引定义（含视觉示意、分步机位/光线/构图口诀、AI 落位坐标与推荐光学参数）
struct MasterStyle: Identifiable, Equatable {
    let id: String
    /// 中文模板名称（4–6 字，清晰直白）
    let name: String
    let enName: String
    let jaName: String
    let origin: String
    /// 一句话风格气质副标题
    let schoolTitle: String
    let domain: MasterSubjectDomain
    /// 模板场景说明与出片秘诀
    let philosophy: String
    /// 取景器顶部实时简短口诀（一行精炼提示）
    let shootingTip: String
    /// 分步导演指引 1：机位与角度
    let cameraPositionTip: String
    /// 分步导演指引 2：光线与曝光
    let lightingTip: String
    /// 分步导演指引 3：构图与快门时机
    let framingTip: String
    /// 适用最佳光线/场景标签
    let bestLight: String
    /// 推荐焦段倍率（0.5x / 1.0x / 2.0x / 3.0x）
    let recommendedZoom: CGFloat
    /// 推荐 3D LUT ID（nil 表示保持原片自然）
    let recommendedLUTID: String?
    /// 推荐拍摄模式（照片 / 智能 HDR / 大光圈 / 慢门 / AI 连拍）
    let recommendedMode: ShootingMode
    /// 若推荐大光圈模式，对应光圈档位
    let recommendedAperture: AperturePreset?
    /// 若推荐慢门模式，对应慢门类型
    let recommendedLongExposureStyle: LongExposureStyle?
    /// 卡片极简矢量示意图类型
    let diagramKind: TemplateDiagramKind

    // 内部 AI 落位与评估参数
    let baseRule: CompositionRule
    let overlayGeometry: MasterOverlayGeometry
    let preferredAspectRatio: AspectRatioMode
    let tonePreset: MasterTonePreset
    let preferredAnchor: CGPoint?
    let triggerElementIDs: [String]

    var localizedName: String {
        switch LocalizationManager.shared.lang {
        case .zh: return name
        case .en: return enName
        case .ja: return jaName
        }
    }

    var focalBadgeLabel: String {
        if recommendedZoom < 0.8 { return "0.5x" }
        if abs(recommendedZoom - 1.0) < 0.08 { return "1x" }
        if abs(recommendedZoom - 2.0) < 0.08 { return "2x" }
        if abs(recommendedZoom - 3.0) < 0.08 { return "3x" }
        return String(format: "%.1fx", recommendedZoom)
    }

    var recommendedLUTName: String {
        guard let id = recommendedLUTID, let lut = FilmLUTLibrary.lut(by: id) else {
            return LocalizationManager.shared.t("原片自然", en: "Natural", ja: "ナチュラル")
        }
        return lut.localizedName
    }
}

/// GS 观帧 v8.1 分块拍摄风格与 34 套全能模板引擎
/// 6 大高频拍摄题材分块（风景 / 人像 / 街拍 / 建筑与夜景 / 静物与美食 / 生态与萌宠），全站去个人署名化
enum MasterPhotographyLibrary {

    static let allMasters: [MasterStyle] = [
        // =====================================================================
        // MARK: - 1. 风景（Landscape · 6 套模板）
        // =====================================================================
        MasterStyle(
            id: "landscape_mountain_depth",
            name: "山岳纵深",
            enName: "Alpine Depth",
            jaName: "山岳三層縦深",
            origin: "风景模板",
            schoolTitle: "前景锚定 · 中景山脊 · 远景云天",
            domain: .landscape,
            philosophy: "用近处岩石或草坡做视觉锚点，中景承托起伏山脊，远方云天克制留白，拍出大画幅空间层次。",
            shootingTip: "压低机位带入前景岩石，让山脊稳居中段并留足云天",
            cameraPositionTip: "切 0.5x~1x 低机位靠近前景石头或林梢，拉开近中远景深",
            lightingTip: "侧逆光最显山体立体纹理，开启智能 HDR 守住云层高光",
            framingTip: "底部 1/4 放前景锚点，主峰落在画面中上区域，保持 0° 水平",
            bestLight: "清晨 · 午后侧光",
            recommendedZoom: 1.0,
            recommendedLUTID: "nordic_epic",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .mountainLayers,
            baseRule: .leadingLines,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .leica3x2,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.50, y: 0.44),
            triggerElementIDs: ["mountain", "snow_mountain", "canyon", "rock"]
        ),
        MasterStyle(
            id: "landscape_eastern_mist",
            name: "云雾留白",
            enName: "Misty Negative",
            jaName: "雲海余白",
            origin: "风景模板",
            schoolTitle: "大片云天呼吸 · 山峦轻落下方",
            domain: .landscape,
            philosophy: "将群峰与树影轻压在画面下三分之一，把三分之二空间交给云雾与天空，松弛悠远充满诗意。",
            shootingTip: "将山峰压低至画面下 1/3，上方留出大片云雾呼吸空间",
            cameraPositionTip: "使用 2x 中长焦压缩远山层次，避开脚下杂乱近景",
            lightingTip: "阴天薄雾或雨后放晴最佳，略提 +0.3 EV 让雾气更清透",
            framingTip: "山脊线落在下 1/3 处，让云层与留白自然占据上方视野",
            bestLight: "晨雾 · 雨后初霁",
            recommendedZoom: 2.0,
            recommendedLUTID: "ink_wash",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .mistyHorizonLow,
            baseRule: .negativeSpace,
            overlayGeometry: .horizonSplit(ratio: 0.66, upperLabel: "云天留白", lowerLabel: "远山层次"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .inkWash,
            preferredAnchor: CGPoint(x: 0.60, y: 0.66),
            triggerElementIDs: ["fog", "cloud", "mountain", "snow_mountain", "tree"]
        ),
        MasterStyle(
            id: "landscape_epic_leading",
            name: "广角溪谷",
            enName: "Valley Leading",
            jaName: "広角渓谷誘導",
            origin: "风景模板",
            schoolTitle: "低机位广角 · 溪流道路汇向主峰",
            domain: .landscape,
            philosophy: "贴近溪流、山路或栈道低机位拍摄，借强烈的透视汇聚感把视线一路推向远方主峰或瀑布。",
            shootingTip: "切 0.5x 低机位贴近溪流或栈道，让线条自然汇向远方主峰",
            cameraPositionTip: "蹲低至离地 40cm 以内，开启 0.5x 超广角强化前景张力",
            lightingTip: "流水场景可配合 2s 丝绸流水慢门，暗部保持自然质感",
            framingTip: "让道路或水岸从画面底角延伸入画，指向视觉中心主体",
            bestLight: "多云漫射 · 黄金时段",
            recommendedZoom: 0.5,
            recommendedLUTID: "coastal_vivid",
            recommendedMode: .longExposure,
            recommendedAperture: nil,
            recommendedLongExposureStyle: .silkyWater,
            diagramKind: .leadingValley,
            baseRule: .leadingLines,
            overlayGeometry: .standard(.leadingLines),
            preferredAspectRatio: .wide16x9,
            tonePreset: .coastalVivid,
            preferredAnchor: CGPoint(x: 0.50, y: 0.38),
            triggerElementIDs: ["valley", "leading", "waterfall", "river"]
        ),
        MasterStyle(
            id: "landscape_minimal_sea",
            name: "极简海平线",
            enName: "Minimal Sea",
            jaName: "極簡水平線",
            origin: "风景模板",
            schoolTitle: "天水 50:50 对称 · 极净治愈",
            domain: .landscape,
            philosophy: "海平线严丝合缝位于画面正中，天空与海面 1:1 绝对均衡，摒弃一切杂物只留时间与宁静。",
            shootingTip: "盯紧 0.0° 水平仪，将海平线严密对齐画面正中位置",
            cameraPositionTip: "1x 或 2x 平视远方，彻底避开岸边游客与护栏杂物",
            lightingTip: "微风雾海或蓝调时刻最出片，可用雾化水面模式柔化海浪",
            framingTip: "机身严守 0.0° 水平，天地各占一半呈现极简艺术感",
            bestLight: "蓝调时刻 · 阴天静海",
            recommendedZoom: 1.0,
            recommendedLUTID: "glacier_swiss_blue",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .centerHorizonSea,
            baseRule: .symmetry,
            overlayGeometry: .horizonSplit(ratio: 0.50, upperLabel: "天 50%", lowerLabel: "海 50%"),
            preferredAspectRatio: .xpan65x24,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["sea", "lake", "water", "beach"]
        ),
        MasterStyle(
            id: "landscape_silent_water",
            name: "静谧水影",
            enName: "Silent Water",
            jaName: "静謐水影",
            origin: "风景模板",
            schoolTitle: "孤立礁石孤舟 · 诗意大留白",
            domain: .landscape,
            philosophy: "在平静湖面或海面中寻找一只孤舟、木桩或礁石，用四周大面积纯净水面衬托孤寂高级感。",
            shootingTip: "把水面孤立主体移至偏侧焦点，四周留出大片纯净水面",
            cameraPositionTip: "使用 2x~3x 长焦提纯画面，只保留唯一主体与水面纹理",
            lightingTip: "柔和散射光下反光最细腻，保持水面低反差层次",
            framingTip: "主体占比控制在 10%–18%，让负空间成为真正的主角",
            bestLight: "清晨静湖 · 柔和阴天",
            recommendedZoom: 2.0,
            recommendedLUTID: "kenna_mist",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .loneWaterSubject,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .square1x1,
            tonePreset: .kennaMist,
            preferredAnchor: CGPoint(x: 0.36, y: 0.60),
            triggerElementIDs: ["lake", "boat", "fog", "water"]
        ),
        MasterStyle(
            id: "landscape_sunset_sky",
            name: "霞光天幕",
            enName: "Sunset Canopy",
            jaName: "霞光ドラマ空",
            origin: "风景模板",
            schoolTitle: "低地平线 1/4 · 满屏戏剧晚霞",
            domain: .landscape,
            philosophy: "将大地与城市轮廓压低至画面最下方 1/4，把近八成画幅完全献给翻涌云海与层次丰富的霞光。",
            shootingTip: "压低地面剪影至底部 1/4，把绝大部分画幅留给云霞",
            cameraPositionTip: "1x 微微仰拍，底部只需保留一点树梢、山脊或建筑剪影",
            lightingTip: "点击最亮云层测光并轻拉 -0.5 EV，色彩饱和度瞬间浓郁",
            framingTip: "让云层最绚烂的亮部落在中上方，避免天空与地面五五对半分",
            bestLight: "日落前后 20 分钟",
            recommendedZoom: 1.0,
            recommendedLUTID: "turner_gold",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .dramaticSunsetSky,
            baseRule: .ruleOfThirds,
            overlayGeometry: .horizonSplit(ratio: 0.76, upperLabel: "戏剧天幕", lowerLabel: "大地剪影"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .turnerGold,
            preferredAnchor: CGPoint(x: 0.50, y: 0.34),
            triggerElementIDs: ["sunset", "cloud", "sky", "sunlight"]
        ),

        // =====================================================================
        // MARK: - 2. 人像（Portrait · 6 套模板）
        // =====================================================================
        MasterStyle(
            id: "portrait_airy_mood",
            name: "情绪留白",
            enName: "Airy Portrait",
            jaName: "情緒余白ポートレート",
            origin: "人像模板",
            schoolTitle: "顺视线大留白 · 清透日系空气感",
            domain: .portrait,
            philosophy: "顺着人物视线或侧脸方向留出大片通透负空间，用轻盈光感与柔和虚化定格细腻呼吸情绪。",
            shootingTip: "人物眼睛移向上侧目标点，顺着TA看的方向留足呼吸空间",
            cameraPositionTip: "2x 人像焦段平视拍摄，人物微侧身 30° 看向画面空旷一侧",
            lightingTip: "选择树荫或窗边柔和散射光，轻拉 +0.3 EV 让肤色通透白皙",
            framingTip: "头顶保留适度留白，严禁将视线前方截死在画面边缘",
            bestLight: "窗边柔光 · 树荫散射",
            recommendedZoom: 2.0,
            recommendedLUTID: "japanese_airy",
            recommendedMode: .aperture,
            recommendedAperture: .f20,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitGazeSpace,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: nil,
            triggerElementIDs: ["person", "face", "flower"]
        ),
        MasterStyle(
            id: "portrait_classic_sidelight",
            name: "古典侧光",
            enName: "Classic Sidelight",
            jaName: "古典サイド光肖像",
            origin: "人像模板",
            schoolTitle: "45° 窗侧光雕塑感 · 眼神聚焦",
            domain: .portrait,
            philosophy: "借助自然侧光勾勒人物鼻梁与脸颊明暗过渡，眼神精准落于上方焦点，质感克制沉静高级。",
            shootingTip: "让人物面向窗侧光 45°，眼神精准落入 AI 目标引导圈",
            cameraPositionTip: "使用 2x~3x 中长焦半身特写，镜头与人物双眼齐平",
            lightingTip: "关掉杂乱顶灯，只保留一侧自然窗光，暗面留出柔和过渡",
            framingTip: "对准靠近镜头的一侧眼睛对焦，肩颈自然舒展不切下巴",
            bestLight: "室内窗光 · 侧光走廊",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_portra_400",
            recommendedMode: .aperture,
            recommendedAperture: .f14,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitSidelight,
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .leica3x2,
            tonePreset: .warmFilm,
            preferredAnchor: CGPoint(x: 0.50, y: 0.34),
            triggerElementIDs: ["person", "face"]
        ),
        MasterStyle(
            id: "portrait_environment",
            name: "电影环境",
            enName: "Cinematic Story",
            jaName: "シネマ環境人物",
            origin: "人像模板",
            schoolTitle: "退后一步带入场景 · 电影帧叙事",
            domain: .portrait,
            philosophy: "告别紧绷大头照，让人物占比缩小至画面的 1/4 左右，与山海、街景或建筑展开电影级空间对话。",
            shootingTip: "退后两步让环境呼吸，把人物放进宽画幅偏侧叙事位",
            cameraPositionTip: "使用 1x 经典 24mm 视角，与人物保持 3–5 米距离带出纵深",
            lightingTip: "黄昏冷暖对比或阴天柔光最显电影感，保留环境纹理细节",
            framingTip: "切 16:9 或 2.39:1 宽幅，人物不必看镜头，走动或远眺更自然",
            bestLight: "黄金时刻 · 电影街景",
            recommendedZoom: 1.0,
            recommendedLUTID: "fuji_classic_chrome",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitEnvironment,
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .wide16x9,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: CGPoint(x: 0.36, y: 0.52),
            triggerElementIDs: ["person", "mountain", "sea", "architecture"]
        ),
        MasterStyle(
            id: "portrait_backlit_halo",
            name: "逆光发丝",
            enName: "Backlit Halo",
            jaName: "逆光ヘイロー",
            origin: "人像模板",
            schoolTitle: "金色轮廓光晕 · 温柔氛围拉满",
            domain: .portrait,
            philosophy: "让夕阳斜照在人物肩头与发丝边缘形成柔和金边光晕，智能 HDR 同步保住面部通透与高光层次。",
            shootingTip: "让太阳位于人物侧后方勾出发丝金边，微调角度防过曝眩光",
            cameraPositionTip: "2x 焦段微移机位，用人物头部或肩部半挡住刺眼太阳本体",
            lightingTip: "开启智能 HDR 兼顾脸部亮度与背景夕阳，避免背景死白",
            framingTip: "深色树影或暗部背景能把金色发丝光晕衬托得极其清晰",
            bestLight: "日落前 40 分钟逆光",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_gold_200",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitBacklitHalo,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .turnerGold,
            preferredAnchor: CGPoint(x: 0.62, y: 0.36),
            triggerElementIDs: ["person", "sunlight", "sunset"]
        ),
        MasterStyle(
            id: "portrait_fullbody_ratio",
            name: "黄金全身",
            enName: "Full Body Pro",
            jaName: "黄金比全身",
            origin: "人像模板",
            schoolTitle: "低机位显腿长 · 脚贴底边头留空",
            domain: .portrait,
            philosophy: "手机降至腰部位置微微上扬 5°，让脚尖贴近画面底部边缘、头顶上方留出三分之一空间，天然拉长身形比例。",
            shootingTip: "机位放低至腰部微仰，脚尖贴近底边且头顶上方留足空间",
            cameraPositionTip: "1x 焦段蹲至腰腹高度，避免 0.5x 边缘把人物脸部拉变形",
            lightingTip: "顺侧光或开阔阴影区最均匀，注意地面杂乱线条避开脚踝",
            framingTip: "双脚落在画面下缘 5%–8% 处，头顶留出 25%–35% 呼吸空间",
            bestLight: "户外开阔光 · 建筑立面",
            recommendedZoom: 1.0,
            recommendedLUTID: "fuji_pro_400h",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitFullBody,
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: CGPoint(x: 0.50, y: 0.42),
            triggerElementIDs: ["person", "street", "architecture"]
        ),
        MasterStyle(
            id: "portrait_duo_narrative",
            name: "双人叙事",
            enName: "Duo Story",
            jaName: "二人ストーリー",
            origin: "人像模板",
            schoolTitle: "自然互动抓拍 · 景深呼应层次",
            domain: .portrait,
            philosophy: "打破并排僵硬站姿，通过一前一后微错位或相视而笑的瞬间，借 AI 连拍优选双人皆睁眼且情绪饱满的一帧。",
            shootingTip: "双人一前一后微错位互动，交由 AI 连拍优选最自然瞬间",
            cameraPositionTip: "1x~2x 略微侧移形成前后景层次，保持双人头部错落有致",
            lightingTip: "选择均匀漫射光确保两人脸部亮度均衡，避免一人遮挡另一人",
            framingTip: "让两人自然交谈、行走或回眸，用 AI 连拍锁定最舒展表情",
            bestLight: "柔和自然光 · 街角咖啡",
            recommendedZoom: 1.5,
            recommendedLUTID: "kodak_portra_400",
            recommendedMode: .burst,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .portraitDuo,
            baseRule: .ruleOfThirds,
            overlayGeometry: .standard(.ruleOfThirds),
            preferredAspectRatio: .leica3x2,
            tonePreset: .kodachrome,
            preferredAnchor: CGPoint(x: 0.50, y: 0.40),
            triggerElementIDs: ["person", "face"]
        ),

        // =====================================================================
        // MARK: - 3. 街拍（Street · 6 套模板）
        // =====================================================================
        MasterStyle(
            id: "street_decisive_moment",
            name: "决定瞬间",
            enName: "Decisive Moment",
            jaName: "決定的瞬間",
            origin: "街拍模板",
            schoolTitle: "先守几何背景 · 静候行人入画",
            domain: .street,
            philosophy: "不要追着路人跑：先找好干净的墙面、台阶或斑马线几何背景，稳住机身静候人物走入目标点的那一秒按下快门。",
            shootingTip: "先稳住干净街道背景，静候行人步入 AI 目标引导圈瞬间抓拍",
            cameraPositionTip: "1x~1.5x（等效 28–35mm）站定预构图，避免边走边拍导致画面歪斜",
            lightingTip: "高反差阳光或干净阴天皆可，徕卡德味或银盐黑白极富纪实张力",
            framingTip: "盯紧目标区域与 0° 水平，行人抬脚迈步的瞬间动态感最强",
            bestLight: "午后街角 · 全天候纪实",
            recommendedZoom: 1.0,
            recommendedLUTID: "leica_chrome",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .streetDecisive,
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .leica3x2,
            tonePreset: .adamsNoir,
            preferredAnchor: nil,
            triggerElementIDs: ["street", "person", "vehicle", "bridge"]
        ),
        MasterStyle(
            id: "street_dramatic_light",
            name: "戏剧光影",
            enName: "Chiaroscuro",
            jaName: "光影ドラマ街拍",
            origin: "街拍模板",
            schoolTitle: "大面积暗部压边 · 窄束高光落点",
            domain: .street,
            philosophy: "主动对阳光高亮处测光并压暗阴影，让建筑阴影形成天然画框，只等孤立行人走入那一道斜射光束。",
            shootingTip: "点按高光区域轻拉 -1.0 EV 压暗阴影，等主体步入明亮光束",
            cameraPositionTip: "1x~2x 寻找天桥下、高楼缝隙或拱廊投下的锐利斜射光斑",
            lightingTip: "点击最亮光斑处向下滑动曝光滑杆 -0.7~-1.3 EV，让暗部沉下去",
            framingTip: "阴影面积占画面 65% 以上，高光中的微小主体会极具戏剧冲击力",
            bestLight: "上午 9 点 · 下午 4 点斜阳",
            recommendedZoom: 2.0,
            recommendedLUTID: "fan_ho_noir",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .streetLightSlash,
            baseRule: .diagonal,
            overlayGeometry: .dynamicDiagonalSlash,
            preferredAspectRatio: .square1x1,
            tonePreset: .fanHoNoir,
            preferredAnchor: CGPoint(x: 0.38, y: 0.62),
            triggerElementIDs: ["street", "sunlight", "architecture"]
        ),
        MasterStyle(
            id: "street_neon_depth",
            name: "城市霓虹",
            enName: "Neon Layers",
            jaName: "都市ネオン縦深",
            origin: "街拍模板",
            schoolTitle: "雨夜玻璃虚化前景 · 电影冷暖氛围",
            domain: .street,
            philosophy: "善用街角橱窗、雨滴车窗或灯牌作虚化前景，用冷蓝夜色与暖橙灯火叠加出沉浸式都市电影纵深。",
            shootingTip: "贴近玻璃或街角虚化前景，平衡霓虹高光与暗部电影色彩",
            cameraPositionTip: "1x~2x 侧身贴近橱窗玻璃或遮挡物边缘，利用反光形成前景层次",
            lightingTip: "轻降 -0.3 EV 防止霓虹灯牌过曝泛白，保留浓郁青橙色泽",
            framingTip: "65:24 XPan 或 16:9 宽幅瞬间放大夜色街道的电影叙事感",
            bestLight: "蓝调入夜 · 雨后霓虹",
            recommendedZoom: 1.0,
            recommendedLUTID: "cinestill_800t",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .streetNeonDepth,
            baseRule: .frameInFrame,
            overlayGeometry: .layeredForeground,
            preferredAspectRatio: .xpan65x24,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: CGPoint(x: 0.62, y: 0.48),
            triggerElementIDs: ["night", "neon", "street", "vehicle"]
        ),
        MasterStyle(
            id: "street_frame_portal",
            name: "门窗框景",
            enName: "Frame Portal",
            jaName: "額縁ストリート",
            origin: "街拍模板",
            schoolTitle: "门廊拱门天然画框 · 视线强聚焦",
            domain: .street,
            philosophy: "透过门洞、窗框、地铁扶手或建筑廊柱向远处取景，把杂乱街头收束进天然画框，纵深感倍增。",
            shootingTip: "透过门洞或窗框向内取景，将核心主体稳稳套进画框中心",
            cameraPositionTip: "1x 稍微靠近外框边缘让框体略带微暗，突出框内明亮世界",
            lightingTip: "由暗处拍向亮处最易形成高对比画框，对框内主体点按测光",
            framingTip: "确保外框横竖端正不倾斜，主体出现在框内留白最干净的位置",
            bestLight: "拱廊通道 · 窗口咖啡馆",
            recommendedZoom: 1.0,
            recommendedLUTID: "ricoh_gr_positive",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .streetFramePortal,
            baseRule: .frameInFrame,
            overlayGeometry: .standard(.frameInFrame),
            preferredAspectRatio: .leica3x2,
            tonePreset: .kodachrome,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["street", "architecture", "bridge"]
        ),
        MasterStyle(
            id: "street_motion_trail",
            name: "慢门流影",
            enName: "Street Motion",
            jaName: "スロー街拍流影",
            origin: "街拍模板",
            schoolTitle: "建筑静止 · 穿梭人流化作动感拖影",
            domain: .street,
            philosophy: "依托手持防抖慢门引擎，让冰冷静止的建筑或孤立人物纹丝不动，而四周匆匆人流与车灯拉出迷人动态虚影。",
            shootingTip: "双手肘夹紧躯干稳持 1–2 秒，定格静建筑与流动人影反差",
            cameraPositionTip: "找栏杆或墙面轻靠稳住手机，选择人流横向穿过的斑马线或地铁口",
            lightingTip: "傍晚或室内暗光下快门拖影更顺滑，避免正午烈日过曝",
            framingTip: "画面中必须有一个静止参照物（建筑/路牌/站立者）衬托流动感",
            bestLight: "傍晚街头 · 地铁站台",
            recommendedZoom: 1.0,
            recommendedLUTID: "fuji_classic_neg",
            recommendedMode: .longExposure,
            recommendedAperture: nil,
            recommendedLongExposureStyle: .silkyWater,
            diagramKind: .streetMotionTrail,
            baseRule: .leadingLines,
            overlayGeometry: .standard(.leadingLines),
            preferredAspectRatio: .wide16x9,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["street", "vehicle", "night"]
        ),
        MasterStyle(
            id: "street_lone_silhouette",
            name: "极简剪影",
            enName: "Pure Silhouette",
            jaName: "極簡シルエット",
            origin: "街拍模板",
            schoolTitle: "高光测光压暗 · 干净人形轮廓",
            domain: .street,
            philosophy: "剥离色彩与杂乱细节，只用纯净高光背景（天空、亮墙或玻璃幕墙）勾勒出一个极致干净的人物剪影动作。",
            shootingTip: "对明亮背景点按并下拉曝光，只保留极简利落的人物轮廓",
            cameraPositionTip: "2x 低角度仰拍避开地面杂物，让人物全身轮廓完整落入亮背景中",
            lightingTip: "点击最亮天空或反光墙面测光并压低 -1.0 EV，暗部纯黑无噪点",
            framingTip: "选择骑车、撑伞、迈步等轮廓辨识度高的姿态，避免人物重叠粘连",
            bestLight: "强逆光墙面 · 夕阳高台",
            recommendedZoom: 2.0,
            recommendedLUTID: "leica_mono_hc",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .streetSilhouette,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .leica3x2,
            tonePreset: .adamsNoir,
            preferredAnchor: CGPoint(x: 0.64, y: 0.62),
            triggerElementIDs: ["person", "sunlight", "sunset", "street"]
        ),

        // =====================================================================
        // MARK: - 4. 建筑与夜景（Architecture · 6 套模板）
        // =====================================================================
        MasterStyle(
            id: "arch_strict_symmetry",
            name: "中轴对称",
            enName: "Strict Symmetry",
            jaName: "厳密中軸対称",
            origin: "建筑模板",
            schoolTitle: "正面平视 0° 水平 · 仪式感镜像秩序",
            domain: .architecture,
            philosophy: "脚步精调至建筑正中轴线，严守 0.0° 水平仪，让左右立面、走廊或拱门严丝合缝镜像平衡，极富视觉庄严感。",
            shootingTip: "移步站正建筑中轴线，盯紧 0.0° 水平仪令左右严丝合缝",
            cameraPositionTip: "1x 正面平视不歪斜，宁可左右多挪半步也要让中心线绝对笔直",
            lightingTip: "柔和阴天或正面均光最能凸显对称质感，避免一侧强阴影破坏平衡",
            framingTip: "将大门、穹顶或走廊尽头稳稳压在画面中心落位点",
            bestLight: "柔和晴阴 · 博物馆/走廊",
            recommendedZoom: 1.0,
            recommendedLUTID: "wes_pastel",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archSymmetry,
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .wide16x9,
            tonePreset: .wesPastel,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["landmark", "architecture"]
        ),
        MasterStyle(
            id: "arch_modern_grid",
            name: "几何秩序",
            enName: "Facade Rhythm",
            jaName: "建築幾何秩序",
            origin: "建筑模板",
            schoolTitle: "立面窗格重复韵律 · 冷静极简高级感",
            domain: .architecture,
            philosophy: "用长焦把现代建筑立面、玻璃幕墙与几何线条拍平拍直，靠重复阵列与克制冷色调构筑画廊级极简美学。",
            shootingTip: "切 2x~3x 消除仰拍畸变，保持立面横竖线条端正克制",
            cameraPositionTip: "站在建筑对面拉开距离，用 2x~3x 长焦截取最具韵律的局部立面",
            lightingTip: "晴朗斜阳会在窗格与百叶间投下极具节奏感的几何阴影",
            framingTip: "剔除天空和地面杂乱元素，让建筑几何阵列表面铺满整幅画面",
            bestLight: "晴天斜阳 · 现代美术馆",
            recommendedZoom: 2.0,
            recommendedLUTID: "glacier_swiss_blue",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archModernGrid,
            baseRule: .leadingLines,
            overlayGeometry: .architecturalGrid,
            preferredAspectRatio: .full,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["architecture", "landmark"]
        ),
        MasterStyle(
            id: "arch_low_angle_sky",
            name: "仰拍天际",
            enName: "Skyline Slash",
            jaName: "仰角スカイライン",
            origin: "建筑模板",
            schoolTitle: "0.5x 贴底仰拍 · 建筑棱角凌厉切天",
            domain: .architecture,
            philosophy: "紧贴建筑底部向上仰拍，让挺拔的棱角与玻璃幕墙沿斜线直刺蓝天，用强烈透视与大面积天空留白制造冲击力。",
            shootingTip: "贴近建筑底部切 0.5x 仰拍，让建筑棱角凌厉刺入蓝天",
            cameraPositionTip: "0.5x 超广角紧贴外墙或转角向上 60° 仰拍，最大化拔高透视张力",
            lightingTip: "晴空蓝天或干净白墙云层下，建筑轮廓对比度最为犀利",
            framingTip: "让建筑外缘从底角斜切入画，上方留出 40%–50% 纯净天空呼吸",
            bestLight: "晴朗蓝天 · 现代摩天楼",
            recommendedZoom: 0.5,
            recommendedLUTID: "shinkai_sky",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archLowAngleSky,
            baseRule: .diagonal,
            overlayGeometry: .standard(.diagonal),
            preferredAspectRatio: .full,
            tonePreset: .shinkaiSky,
            preferredAnchor: CGPoint(x: 0.38, y: 0.62),
            triggerElementIDs: ["architecture", "sky", "landmark"]
        ),
        MasterStyle(
            id: "arch_blue_hour_reflect",
            name: "蓝调倒影",
            enName: "Blue Hour Mirror",
            jaName: "ブルーアワー反射",
            origin: "建筑模板",
            schoolTitle: "日落后 15 分钟蓝调 · 玻璃水面镜像",
            domain: .architecture,
            philosophy: "抓住日落后天空泛起深邃蓝调、建筑室内暖灯初亮的黄金 15 分钟，贴近水洼或镜面池拍摄冷暖镜像大片。",
            shootingTip: "手机倒置贴近水面或雨后地面，定格蓝调天空与暖灯镜像",
            cameraPositionTip: "将手机倒拿让镜头距地面/水面仅 2cm，倒影瞬间清晰完整",
            lightingTip: "日落后 15 分钟蓝调与室内暖灯色温形成顶级冷暖撞色",
            framingTip: "开启智能 HDR 压住灯箱高光，保持 0.0° 水平令倒影上下呼应",
            bestLight: "日落后 15 分钟 · 雨后夜地",
            recommendedZoom: 1.0,
            recommendedLUTID: "leica_eternal",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archWaterReflect,
            baseRule: .symmetry,
            overlayGeometry: .horizonSplit(ratio: 0.50, upperLabel: "建筑实景", lowerLabel: "蓝调镜像"),
            preferredAspectRatio: .wide16x9,
            tonePreset: .nordicEpic,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["architecture", "water", "night", "lake"]
        ),
        MasterStyle(
            id: "arch_spiral_depth",
            name: "旋转纵深",
            enName: "Spiral Vortex",
            jaName: "螺旋空間縦深",
            origin: "建筑模板",
            schoolTitle: "旋转楼梯与穹顶 · 极强中心吸附力",
            domain: .architecture,
            philosophy: "在旋转楼梯井或建筑穹顶正下方垂直俯仰，让层层回旋的几何弧线把观者视线牢牢吸入画面中心。",
            shootingTip: "垂直俯拍或仰拍对齐楼梯井中心，让回旋线条向内收束",
            cameraPositionTip: "0.5x 超广角贴近扶手居中对准漩涡中心（注意握稳防滑落）",
            lightingTip: "顶部天窗自然洒下的明暗渐变最能强化空间深度",
            framingTip: "尽量将漩涡最深处放在画面中心或黄金偏侧点，线条越纯净越高级",
            bestLight: "美术馆旋梯 · 天窗穹顶",
            recommendedZoom: 0.5,
            recommendedLUTID: "silver_minimal",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archSpiralDepth,
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .full,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["architecture", "landmark"]
        ),
        MasterStyle(
            id: "arch_city_nightscape",
            name: "璀璨夜景",
            enName: "City Nightscape",
            jaName: "都市夜景ハイダイナミック",
            origin: "建筑模板",
            schoolTitle: "压高光保暗部 · 通透无噪城市天际",
            domain: .architecture,
            philosophy: "融合三帧智能 HDR 与暗部智能降噪，精准守住摩天楼万家灯火与霓虹高光，呈现通透克制的电影级城市夜景。",
            shootingTip: "稳持机身并轻降 -0.3 EV 守住高光灯火，交由智能 HDR 合成",
            cameraPositionTip: "1x~2x 寻找高处观景台、江边或过街天桥，轻靠栏杆提升稳定性",
            lightingTip: "轻降曝光避免大片灯光惨白溢出，暗部自动启动高 ISO 降噪",
            framingTip: "建筑群底缘保持水平，车流丰富时也可一键切入慢门车轨模式",
            bestLight: "入夜城市天际 · 江畔夜景",
            recommendedZoom: 1.0,
            recommendedLUTID: "teal_orange_cinema",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .archCityNight,
            baseRule: .ruleOfThirds,
            overlayGeometry: .horizonSplit(ratio: 0.62, upperLabel: "夜空天际", lowerLabel: "璀璨灯火"),
            preferredAspectRatio: .xpan65x24,
            tonePreset: .cinematicTealOrange,
            preferredAnchor: CGPoint(x: 0.50, y: 0.56),
            triggerElementIDs: ["night", "neon", "architecture", "landmark"]
        ),

        // =====================================================================
        // MARK: - 5. 静物与美食（Still Life · 5 套模板）
        // =====================================================================
        MasterStyle(
            id: "still_flatlay_table",
            name: "桌面俯拍",
            enName: "Zen Flatlay",
            jaName: "垂直フラットレイ",
            origin: "静物模板",
            schoolTitle: "垂直 90° 平行桌面 · 杂志平面美学",
            domain: .stillLife,
            philosophy: "镜头完全垂直向下 90° 对准俯拍双十字靶心，把咖啡、书本与餐盘化作利落克制的杂志平面几何构图。",
            shootingTip: "垂直向下对齐中央俯拍双十字靶心，清理桌角多余杂物",
            cameraPositionTip: "1x~1.5x 垂直正对桌面，手臂伸直避免身体遮挡头顶光线投下阴影",
            lightingTip: "窗边自然侧光最佳，避开正上方刺眼射灯造成餐具死硬反光",
            framingTip: "主器物居中或呈三角错落排布，边缘器物可适度出画增强延伸感",
            bestLight: "靠窗桌面 · 咖啡馆桌拍",
            recommendedZoom: 1.0,
            recommendedLUTID: "morandi_muted",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .stillFlatlay,
            baseRule: .symmetry,
            overlayGeometry: .centerAxisStrict,
            preferredAspectRatio: .square1x1,
            tonePreset: .morandiMuted,
            preferredAnchor: CGPoint(x: 0.50, y: 0.50),
            triggerElementIDs: ["food", "coffee", "object"]
        ),
        MasterStyle(
            id: "still_warm_food",
            name: "侧光美食",
            enName: "Gourmet 45°",
            jaName: "サイド光グルメ",
            origin: "静物模板",
            schoolTitle: "45° 经典食客视角 · 2x 质感拉满",
            domain: .stillLife,
            philosophy: "模拟坐下享用的 45° 自然视角，切 2x 中焦消除广角变形并用大光圈虚化凌乱背景，让食物色泽诱人立体。",
            shootingTip: "切 2x 以 45° 俯角贴近主菜，用柔和虚化剥离背景杂物",
            cameraPositionTip: "2x 焦段距离主菜约 35–45cm，45° 俯角兼顾菜品高度与盘面层次",
            lightingTip: "让窗户位于食物侧后方（侧逆光），能瞬间点亮汤汁与拉花油润光泽",
            framingTip: "焦点牢牢锁在最诱人的前排纹理上，后方配菜自然化作奶油虚化",
            bestLight: "窗边侧逆光 · 餐厅暖光",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_gold_200",
            recommendedMode: .aperture,
            recommendedAperture: .f20,
            recommendedLongExposureStyle: nil,
            diagramKind: .stillFoodAngle,
            baseRule: .ruleOfThirds,
            overlayGeometry: .goldenTriangle,
            preferredAspectRatio: .full,
            tonePreset: .warmFilm,
            preferredAnchor: CGPoint(x: 0.50, y: 0.54),
            triggerElementIDs: ["food", "coffee"]
        ),
        MasterStyle(
            id: "still_minimal_object",
            name: "极简器物",
            enName: "Minimal Object",
            jaName: "極簡オブジェクト",
            origin: "静物模板",
            schoolTitle: "剥离干扰 · 放大器物材质雕塑感",
            domain: .stillLife,
            philosophy: "只留一件核心器物与极度干净的背景，借助柔和侧光放大陶瓷、金属或玻璃本身的肌理与光影过渡。",
            shootingTip: "把单一器物移至焦点，确保四周背景纯净无多余线条干扰",
            cameraPositionTip: "2x~3x 齐物平视拍摄，最能还原器物优雅端庄的真实比例",
            lightingTip: "单一方向柔光勾勒柔和明暗面，高光反射克制不刺眼",
            framingTip: "四周留出充足纯净空白，让观者注意力 100% 落在质感本身",
            bestLight: "纯色墙面 · 柔和窗光",
            recommendedZoom: 2.0,
            recommendedLUTID: "hasselblad_natural",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .stillMinimalObject,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .square1x1,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.50, y: 0.52),
            triggerElementIDs: ["object", "coffee"]
        ),
        MasterStyle(
            id: "still_coffee_sunbeam",
            name: "咖啡光影",
            enName: "Cafe Sunbeam",
            jaName: "カフェ光と影",
            origin: "静物模板",
            schoolTitle: "午后斜阳长影 · 慵懒胶片呼吸感",
            domain: .stillLife,
            philosophy: "捕捉午后阳光透过玻璃杯、百叶窗或绿植洒在木桌上的修长光影，把一杯普通咖啡拍出胶片电影质感。",
            shootingTip: "把咖啡杯与拉长的桌面斜影一并收进画面，微降 EV 保高光",
            cameraPositionTip: "1.5x~2x 略微侧身低角度拍摄，将玻璃杯折射光斑完整纳入镜头",
            lightingTip: "点击亮部桌面轻拉 -0.4 EV，木纹质感与拉长阴影瞬间深邃",
            framingTip: "主体咖啡杯偏放一侧，留出另一侧承载修长光影与窗花斑驳",
            bestLight: "午后 3–5 点窗边斜阳",
            recommendedZoom: 2.0,
            recommendedLUTID: "warm_oil_film",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .stillCoffeeBeam,
            baseRule: .diagonal,
            overlayGeometry: .dynamicDiagonalSlash,
            preferredAspectRatio: .leica3x2,
            tonePreset: .warmFilm,
            preferredAnchor: CGPoint(x: 0.36, y: 0.56),
            triggerElementIDs: ["coffee", "sunlight", "food"]
        ),
        MasterStyle(
            id: "still_botanical_closeup",
            name: "花卉特写",
            enName: "Botanical Glow",
            jaName: "ボタニカル近接",
            origin: "静物模板",
            schoolTitle: "长焦大光圈虚化 · 花瓣通透发光",
            domain: .stillLife,
            philosophy: "用 2x~3x 聚焦一枝花朵与花蕊，借柔和逆光让花瓣呈现半透明发光质感，背景化作丝滑奶油散景。",
            shootingTip: "切 2x~3x 聚焦单朵主花，借大光圈将繁杂枝叶彻底虚化",
            cameraPositionTip: "靠近至最近对焦距离，避开杂乱花丛只选形态最舒展的一枝",
            lightingTip: "逆光或侧逆光穿透花瓣时通透感最强，略提 +0.2 EV 更显娇嫩",
            framingTip: "把主花置于偏侧视觉焦点，让花茎自然斜向伸出画面边缘",
            bestLight: "清晨露珠 · 逆光花丛",
            recommendedZoom: 3.0,
            recommendedLUTID: "fuji_pro_400h",
            recommendedMode: .aperture,
            recommendedAperture: .f14,
            recommendedLongExposureStyle: nil,
            diagramKind: .stillBotanical,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: CGPoint(x: 0.62, y: 0.40),
            triggerElementIDs: ["flower", "tree"]
        ),

        // =====================================================================
        // MARK: - 6. 生态与萌宠（Wildlife & Pets · 5 套模板）
        // =====================================================================
        MasterStyle(
            id: "animal_eye_level",
            name: "齐眼平视",
            enName: "Eye-Level Pet",
            jaName: "目線ペット紀実",
            origin: "萌宠模板",
            schoolTitle: "蹲低与眼神齐平 · 拍出平等灵魂感",
            domain: .animal,
            philosophy: "不要居高临下俯拍！蹲低甚至把手机贴近地面，与猫咪或狗狗眼神完全齐平，留出它张望方向的呼吸空间。",
            shootingTip: "放低手机与宠物眼神完全齐平，顺着它张望的方向留白",
            cameraPositionTip: "1x~2x 将手机倒持贴近地板高度，与小动物眼睛保持同一水平面",
            lightingTip: "面向窗户让宠物眼睛出现明亮眼神光，生命力瞬间跃然屏上",
            framingTip: "双击锁定宠物面部，让双眸落入中上区域，视线前方留足空白",
            bestLight: "室内窗光 · 草坪午后",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_portra_400",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .animalEyeLevel,
            baseRule: .ruleOfThirds,
            overlayGeometry: .eyeLevelBand(y: 0.42),
            preferredAspectRatio: .full,
            tonePreset: .kodachrome,
            preferredAnchor: CGPoint(x: 0.50, y: 0.42),
            triggerElementIDs: ["cat", "dog", "pet", "animal"]
        ),
        MasterStyle(
            id: "animal_backlit_fur",
            name: "逆光毛发",
            enName: "Golden Fur Rim",
            jaName: "逆光シルエット毛並み",
            origin: "萌宠模板",
            schoolTitle: "侧逆光绒毛金边 · 高级生态肖像",
            domain: .animal,
            philosophy: "用干净暗色背景与斜射逆光勾勒小动物耳朵与脊背上发光的绒毛轮廓，质感宛如杂志生态大片。",
            shootingTip: "寻找深色简洁背景，借侧逆光点亮宠物毛发发光轮廓",
            cameraPositionTip: "2x 焦段微调站位，把深色地板、树荫或暗墙收作纯净背景",
            lightingTip: "让斜阳从宠物侧后方打来，高光绒毛发亮且面部仍保留细节",
            framingTip: "保持背景无杂物，主体略偏画面一侧呈现庄重优雅的轮廓线条",
            bestLight: "日落斜阳 · 窗边逆光",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_gold_200",
            recommendedMode: .smartHDR,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .animalBacklitFur,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .leica3x2,
            tonePreset: .warmFilm,
            preferredAnchor: CGPoint(x: 0.40, y: 0.46),
            triggerElementIDs: ["cat", "dog", "animal", "sunlight"]
        ),
        MasterStyle(
            id: "animal_action_burst",
            name: "灵动抓拍",
            enName: "Action Burst",
            jaName: "動的ベスト連写",
            origin: "萌宠模板",
            schoolTitle: "AI 优选连拍 · 零糊片定格奔跑跳跃",
            domain: .animal,
            philosophy: "面对好动的萌宠或飞鸟，自动启用 AI 优选连拍与 DINOv2 死锁追踪，多帧连拍后自动挑出最清晰灵动的一帧。",
            shootingTip: "在运动前方留出奔跑空间，直接按快门交由 AI 连拍优选最清帧",
            cameraPositionTip: "1x~2x 蹲低迎向宠物奔跑方向，提前预留画面前景空位",
            lightingTip: "户外充足光线可获得极高快门速度，彻底冻结毛发与水花动态",
            framingTip: "主体放在奔跑来向一侧，前方留出至少一半画幅承载速度感",
            bestLight: "户外晴天 · 公园草坪",
            recommendedZoom: 2.0,
            recommendedLUTID: "kodak_ektar_100",
            recommendedMode: .burst,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .animalActionBurst,
            baseRule: .goldenSpiral,
            overlayGeometry: .standard(.goldenSpiral),
            preferredAspectRatio: .leica3x2,
            tonePreset: .kodachrome,
            preferredAnchor: nil,
            triggerElementIDs: ["dog", "cat", "bird", "wildlife", "animal"]
        ),
        MasterStyle(
            id: "animal_wild_space",
            name: "旷野留白",
            enName: "Wild Solitude",
            jaName: "曠野ネイチャー余白",
            origin: "萌宠模板",
            schoolTitle: "长焦不打扰 · 自然生灵与天地对话",
            domain: .animal,
            philosophy: "保持尊重距离用 3x 长焦记录枝头飞鸟、草地生灵或海鸥，留出大片旷野、天空或水面空间，自然克制耐看。",
            shootingTip: "切 3x 远距不惊扰生灵，留出大片自然背景衬托呼吸感",
            cameraPositionTip: "使用 3x 长焦保持安静距离，避免快速移动惊飞鸟类或小动物",
            lightingTip: "柔和侧光或清晨薄雾能营造极其沉静的自然纪录片氛围",
            framingTip: "主体只占画面的 1/5 以内，让枝干或地平线自然托起生灵",
            bestLight: "公园林间 · 湖畔晨光",
            recommendedZoom: 3.0,
            recommendedLUTID: "fuji_classic_chrome",
            recommendedMode: .photo,
            recommendedAperture: nil,
            recommendedLongExposureStyle: nil,
            diagramKind: .animalWildSpace,
            baseRule: .negativeSpace,
            overlayGeometry: .standard(.negativeSpace),
            preferredAspectRatio: .wide16x9,
            tonePreset: .silverMinimal,
            preferredAnchor: CGPoint(x: 0.36, y: 0.48),
            triggerElementIDs: ["bird", "wildlife", "animal", "tree"]
        ),
        MasterStyle(
            id: "animal_bokeh_closeup",
            name: "柔焦特写",
            enName: "Pet Bokeh Portrait",
            jaName: "ボケ特写ポートレート",
            origin: "萌宠模板",
            schoolTitle: "f/1.4 物理景深 · 湿润双眸奶油虚化",
            domain: .animal,
            philosophy: "开启 DepthAnythingV2 大光圈物理虚化，用 2x 聚焦宠物清澈湿润的双眸与鼻尖，杂乱家居瞬间化作梦幻散景。",
            shootingTip: "2x 轻声呼唤吸引目光，用大光圈牢牢聚焦清澈双眸",
            cameraPositionTip: "2x 焦段距宠物面部约 50cm，拿小零食举在镜头正上方吸引看镜头",
            lightingTip: "正面柔和散射光能让宠物瞳孔清澈发亮，避免暗光强闪光灯",
            framingTip: "耳朵完整保留不裁切，让双眼精准落入中上目标圆环",
            bestLight: "室内窗边 · 柔光客厅",
            recommendedZoom: 2.0,
            recommendedLUTID: "fuji_pro_400h",
            recommendedMode: .aperture,
            recommendedAperture: .f14,
            recommendedLongExposureStyle: nil,
            diagramKind: .animalBokehFace,
            baseRule: .ruleOfThirds,
            overlayGeometry: .eyeLevelBand(y: 0.40),
            preferredAspectRatio: .full,
            tonePreset: .japaneseAiry,
            preferredAnchor: CGPoint(x: 0.50, y: 0.40),
            triggerElementIDs: ["cat", "dog", "pet", "animal"]
        )
    ]

    static let defaultMaster: MasterStyle = master(by: "street_decisive_moment") ?? allMasters[0]

    static func master(by id: String) -> MasterStyle? {
        allMasters.first { $0.id == id }
    }

    static func masters(in domain: MasterSubjectDomain) -> [MasterStyle] {
        allMasters.filter { $0.domain == domain }
    }

    /// GS 全域美学大脑自动路由：融合实时主体、语义、千类场景模型、视线、门窗框景、光影与姿态，自动匹配 34 套模板中最优指引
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

        // 1. 垂直俯拍桌面/静物 → 桌面俯拍
        if isTopDown {
            return master(by: "still_flatlay_table") ?? defaultMaster
        }

        // 2. 生态与萌宠
        if scene == .pet || groups.contains(.animal) || sceneLUT == "kodak_ektar_100" {
            if ids.contains("bird") || ids.contains("wildlife") {
                return master(by: "animal_wild_space") ?? defaultMaster
            }
            if lighting.isBacklit {
                return master(by: "animal_backlit_fur") ?? defaultMaster
            }
            return master(by: "animal_eye_level") ?? defaultMaster
        }

        // 3. 情绪人像
        if scene == .portrait {
            if lighting.isBacklit {
                return master(by: "portrait_backlit_halo") ?? defaultMaster
            }
            if frameBox != nil {
                return master(by: "street_frame_portal") ?? defaultMaster
            }
            if gaze != .none || lighting.backgroundCleanliness > 0.68 {
                return master(by: "portrait_airy_mood") ?? defaultMaster
            }
            if groups.contains(.mountain) || groups.contains(.water) {
                return master(by: "portrait_environment") ?? defaultMaster
            }
            if groups.contains(.urban) || ids.contains("street") {
                return master(by: "street_decisive_moment") ?? defaultMaster
            }
            return master(by: "portrait_classic_sidelight") ?? defaultMaster
        }

        // 3b. 强室内/桌面静物与美食优先判定（绝不让室内桌拍被误路由至户外天空/霞光）
        let hasIndoorOrDesk = ids.contains("deskStationery") || ids.contains("aestheticObject") || ids.contains("interior")
        let hasFoodOrDrink = groups.contains(.food) || ids.contains("food") || ids.contains("drink") || ids.contains("dessert")
        if hasFoodOrDrink {
            if (ids.contains("drink") || ids.contains("coffee")) && ids.contains("sunbeam") {
                return master(by: "still_coffee_sunbeam") ?? defaultMaster
            }
            return master(by: "still_warm_food") ?? defaultMaster
        }
        if hasIndoorOrDesk && !groups.contains(.mountain) && !groups.contains(.water) {
            if ids.contains("deskStationery") {
                return master(by: "still_flatlay_table") ?? defaultMaster
            }
            return master(by: "still_minimal_object") ?? defaultMaster
        }

        // 4. 风景（山川 / 水海 / 真实霞光云海）
        if groups.contains(.mountain) || ids.contains("mountain") || ids.contains("snow_mountain") || sceneLUT == "nordic_epic" {
            if ids.contains("fog") || ids.contains("cloud") {
                return master(by: "landscape_eastern_mist") ?? defaultMaster
            }
            if ids.contains("leading") || ids.contains("waterfall") || ids.contains("valley") {
                return master(by: "landscape_epic_leading") ?? defaultMaster
            }
            return master(by: "landscape_mountain_depth") ?? defaultMaster
        }

        if groups.contains(.water) || ids.contains("sea") || ids.contains("lake") || ids.contains("river") || sceneLUT == "coastal_vivid" {
            if ids.contains("sea") && lighting.backgroundCleanliness > 0.56 {
                return master(by: "landscape_minimal_sea") ?? defaultMaster
            }
            if ids.contains("fog") || ids.contains("lake") || ids.contains("boat") {
                return master(by: "landscape_silent_water") ?? defaultMaster
            }
            return master(by: "landscape_epic_leading") ?? defaultMaster
        }

        // 仅在真正检测到「霞光/日落/晚霞」时才路由至霞光天幕，不再把普通晴空或白墙误判成霞光！
        if ids.contains("sunset") {
            return master(by: "landscape_sunset_sky") ?? defaultMaster
        }
        if (ids.contains("fog") || ids.contains("cloud")) && !groups.contains(.urban) {
            return master(by: "landscape_eastern_mist") ?? defaultMaster
        }

        // 5. 街拍 / 框景 / 夜景
        if frameBox != nil {
            return master(by: "street_frame_portal") ?? defaultMaster
        }
        if scene == .night || ids.contains("neon") || ids.contains("night") || sceneLUT == "cinestill_800t" {
            if ids.contains("architecture") || ids.contains("landmark") {
                return master(by: "arch_city_nightscape") ?? defaultMaster
            }
            return master(by: "street_neon_depth") ?? defaultMaster
        }
        if ids.contains("street") || ids.contains("bridge") || ids.contains("vehicle") {
            if lighting.isBacklit {
                return master(by: "street_dramatic_light") ?? defaultMaster
            }
            return master(by: "street_decisive_moment") ?? defaultMaster
        }

        // 6. 建筑与空间
        if scene == .architecture || groups.contains(.urban) || sceneLUT == "leica_chrome" {
            if ids.contains("landmark") {
                return master(by: "arch_strict_symmetry") ?? defaultMaster
            }
            if ids.contains("sky") {
                return master(by: "arch_low_angle_sky") ?? defaultMaster
            }
            return master(by: "arch_modern_grid") ?? defaultMaster
        }

        // 7. 静物与花卉（兜底）
        if scene == .stillLife || groups.contains(.object) || ids.contains("flower") || ids.contains("sakura") || ids.contains("plant") {
            if ids.contains("flower") || ids.contains("sakura") || ids.contains("plant") {
                return master(by: "still_botanical_closeup") ?? defaultMaster
            }
            return master(by: "still_minimal_object") ?? defaultMaster
        }

        if ids.contains("sky") {
            return master(by: "landscape_mountain_depth") ?? defaultMaster
        }

        return master(by: "still_minimal_object") ?? defaultMaster
    }
}
