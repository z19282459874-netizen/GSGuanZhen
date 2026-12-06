package com.gs.guanzhen.core

enum class StyleDomain(
    val titleZh: String,
    val subtitleZh: String
) {
    LANDSCAPE("风景", "山海云霞 · 极简水境"),
    PORTRAIT("人像", "情绪逆光 · 环境人像"),
    STREET("街拍", "决定瞬间 · 框景光影"),
    ARCHITECTURE("建筑与夜景", "中轴对称 · 蓝调天际"),
    STILL_LIFE("静物与美食", "桌面俯拍 · 咖啡器物"),
    ANIMAL("生态与萌宠", "低机平视 · 柔焦双眸")
}

data class ShootingTemplate(
    val id: String,
    val name: String,
    val domain: StyleDomain,
    val schoolTitle: String,
    val shootingTip: String,
    val cameraPositionTip: String,
    val lightingTip: String,
    val framingTip: String,
    val bestLight: String,
    val recommendedZoom: Float,
    val recommendedLUTID: String,
    val recommendedMode: ShootingMode,
    val recommendedAperture: AperturePreset?,
    val preferredAspectRatio: AspectRatioMode,
    val targetAnchorX: Float,
    val targetAnchorY: Float
)

/**
 * 与 iOS v8.2 100% 同步的 6 大分块 × 34 套精选拍摄模板库
 */
object TemplateLibrary {
    val allTemplates: List<ShootingTemplate> = listOf(
        // 1. 风景 (6)
        ShootingTemplate(
            "landscape_mountain_depth", "层峦远山", StyleDomain.LANDSCAPE,
            "前中远三层空间 · 低地平线大留白",
            "稳住 0° 水平仪，将山脊线压低至画面下 1/3",
            "切 2x 长焦压缩远近山峦层次，或 1x 收纳完整前景",
            "顺侧光最能勾勒山脊明暗体积，轻拉 -0.3 EV 保云层质感",
            "近景岩石/草木压底角，山脉落中下层，上方留足天空呼吸",
            "清晨 · 晴朗侧光", 2.0f, "nordic_epic", ShootingMode.PHOTO, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.64f
        ),
        ShootingTemplate(
            "landscape_minimal_sea", "极简海平", StyleDomain.LANDSCAPE,
            "1:1 静谧海天 · 绝佳留白与慢门丝滑",
            "死守 0.0° 水平线，画面只留海天与一处孤立焦点",
            "1x 站稳低角度平视海面，清理边缘礁石杂物",
            "阴天漫射光或蓝调时刻最出高级极简灰蓝调",
            "海平面严格居中或落于下 1/3，孤舟/礁石落在偏侧黄金点",
            "蓝调时刻 · 阴天海雾", 1.0f, "kenna_mist", ShootingMode.LONG_EXPOSURE, null, AspectRatioMode.SQUARE_1X1, 0.50f, 0.62f
        ),
        ShootingTemplate(
            "landscape_sunset_sky", "霞光天幕", StyleDomain.LANDSCAPE,
            "大面积云霞主视觉 · 地景压低成剪影",
            "压低地面剪影至底部 1/4，把绝大部分画幅留给云霞",
            "0.5x~1x 略微仰拍，避开杂乱电线杆与近处楼顶",
            "点按最亮云层测光并轻降 -0.5 EV，留住金红晚霞层次",
            "地面仅留 20%–25% 剪影衬托，云霞纹理自然向中心延伸",
            "日落前后 20 分钟", 1.0f, "turner_gold", ShootingMode.SMART_HDR, null, AspectRatioMode.XPAN_65X24, 0.50f, 0.72f
        ),
        ShootingTemplate(
            "landscape_eastern_mist", "水墨云岚", StyleDomain.LANDSCAPE,
            "东方留白意境 · 山雾轻盈流动",
            "用 2x 截取山腰云雾最飘逸的局部，切忌贪全",
            "2x~3x 远距平拍，剥离杂乱近景只留远山与雾带",
            "雨后初霁或清晨逆侧光，保留浅灰雾气层次切勿过暗",
            "画面保留 40% 以上云雾留白，远山呈斜线错落入画",
            "雨后清晨 · 山间薄雾", 2.0f, "ink_wash", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.62f, 0.58f
        ),
        ShootingTemplate(
            "landscape_epic_leading", "纵深公路", StyleDomain.LANDSCAPE,
            "0.5x 低机位广角 · 道路河流直指远方",
            "蹲低机位切 0.5x，让道路线条从底角汇聚向画面深处",
            "机位压低至距地 40–60cm，强化前景路面拉伸纵深",
            "侧逆光可拉出路面质感，开启智能 HDR 兼顾天光与暗部",
            "引导线从左右底角出发，汇聚点落在中轴或上 1/3 处",
            "晴朗侧光 · 旅途公路", 0.5f, "coastal_vivid", ShootingMode.SMART_HDR, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.42f
        ),
        ShootingTemplate(
            "landscape_silent_water", "镜面湖光", StyleDomain.LANDSCAPE,
            "绝对中线对称 · 贴近水面拍完美倒影",
            "将手机倒置贴近水面，对齐 0.0° 水平仪令上下完全镜像",
            "倒拿手机令镜头贴近水面 3–5cm，倒影完整度立升",
            "无风清晨顺光最通透，注意避开水面刺眼反光点",
            "岸线严格压在正中央 50% 线，上下实景与倒影一比一呼应",
            "无风清晨 · 蓝调湖畔", 1.0f, "glacier_swiss_blue", ShootingMode.PHOTO, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.50f
        ),

        // 2. 人像 (6)
        ShootingTemplate(
            "portrait_classic_sidelight", "立体侧光", StyleDomain.PORTRAIT,
            "2x 中焦 + 45° 窗侧柔光 · 雕琢立体五官",
            "让人物侧脸迎向窗户 45°，双眼精准落入中上黄金点",
            "切 2x（约 50mm）与人物视线平齐，零广角畸变显脸小",
            "单侧自然窗光勾勒明暗面，避开正顶直射硬阴影",
            "头顶留出约 12% 呼吸感，切勿在脖子或关节处生硬裁切",
            "靠窗漫射光 · 室内柔光", 2.0f, "kodak_portra_400", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.FULL, 0.50f, 0.34f
        ),
        ShootingTemplate(
            "portrait_airy_mood", "空气情绪", StyleDomain.PORTRAIT,
            "视线前方大留白 · 电影感清透呼吸",
            "将人物偏放画面一侧，在视线看向的方向留出 60% 留白",
            "2x 略微侧身抓拍，引导人物自然望向窗外或远方",
            "轻提 +0.3 EV 让肤色通透白皙，顺柔光最出日系空气感",
            "人物落左/右 1/3 竖线，视线前方背景尽量纯色简洁",
            "阴天柔光 · 树荫窗畔", 2.0f, "japanese_airy", ShootingMode.APERTURE, AperturePreset.F20, AspectRatioMode.LEICA_3X2, 0.34f, 0.36f
        ),
        ShootingTemplate(
            "portrait_backlit_halo", "逆光发丝", StyleDomain.PORTRAIT,
            "夕阳轮廓金边 · 梦幻发光发丝",
            "背对夕阳站位，用人物头部半遮太阳拍出金色发丝光",
            "2x 微低角度拍摄，寻找深色树影/墙面衬托发丝高光",
            "点击人脸测光并轻提 +0.3 EV，让面部明亮且边缘发光",
            "人物置中偏下，让斜射暖阳从肩膀或发梢轻轻溢出",
            "日落前 45 分钟黄金光", 2.0f, "kodak_portra_800", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.FULL, 0.50f, 0.38f
        ),
        ShootingTemplate(
            "portrait_environment", "环境人像", StyleDomain.PORTRAIT,
            "人物与风景交融 · 故事感旅行大片",
            "退后两步用 1x 纳入宏大场景，人物占画面 1/4 更显高级",
            "1x 全身取景，机位略低至腰部高度自然拉长身形比例",
            "顺侧光兼顾人物肤色与环境细节，大光比时切智能 HDR",
            "人物落左下或右下黄金点，留出 70% 空间交代绝美环境",
            "户外晴阴 · 旅拍街头", 1.0f, "fuji_classic_chrome", ShootingMode.PHOTO, null, AspectRatioMode.WIDE_16X9, 0.34f, 0.58f
        ),
        ShootingTemplate(
            "portrait_cinema_closeup", "电影特写", StyleDomain.PORTRAIT,
            "2.39:1 宽银幕 · 眼神光情绪拉满",
            "贴近用 2x 聚焦双眸，让宽银幕上下遮幅收束出强烈电影感",
            "2x~3x 仅截取肩部以上，微侧头展现下颌线与眼神光",
            "让人物眼中映出一抹窗户或反光板亮光，瞬间有戏",
            "双眼严格落在宽银幕上 1/3 线，画面左右保留自然留白",
            "室内暖灯 · 傍晚街角", 2.0f, "fuji_eterna", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.CINEMA_239, 0.50f, 0.38f
        ),
        ShootingTemplate(
            "portrait_night_bokeh", "夜色人像", StyleDomain.PORTRAIT,
            "f/1.4 奶油光斑 · 霓虹冷暖肤色通透",
            "让霓虹灯墙位于人物身后 3 米外，大光圈化作梦幻圆光斑",
            "2x 贴近人物半身，避开背景杂乱强射灯直射镜头",
            "找橱窗或路灯正面柔光补亮面部，避开顶光在眼下留黑影",
            "眼睛锁焦并稳持 0.3 秒，背景彩色光斑均匀分布两侧",
            "入夜商圈 · 橱窗霓虹", 2.0f, "cinestill_800t", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.FULL, 0.50f, 0.36f
        ),

        // 3. 街拍 (6)
        ShootingTemplate(
            "street_decisive_moment", "决定瞬间", StyleDomain.STREET,
            "1x 黄金焦段 · 提前预构图守株待兔",
            "先找好干净几何背景构图，等待行人步入黄金焦点瞬间按下",
            "1x（24–28mm）保持自然平视或腰平盲拍视角，纪实感十足",
            "晴天斜阳下的强烈明暗分界线是绝佳天然舞台",
            "人物运动方向前方留白 60%，画面干净无多余干扰路人",
            "全天候街头 · 斑马线", 1.0f, "fuji_classic_chrome", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.36f, 0.54f
        ),
        ShootingTemplate(
            "street_dramatic_light", "光影斜切", StyleDomain.STREET,
            "强明暗对比 · 压低 EV 只留高光戏眼",
            "点按最亮高光处下压 -1.0 EV，让斜射光束与剪影极具戏剧张力",
            "1.5x~2x 寻找巷口、高架桥下或玻璃反射形成的斜切亮区",
            "大幅压暗背景杂物至纯黑，只留明亮光带与踏入其中的行人",
            "让光影交界线沿对角线斜切画面，人物恰步入最亮光斑",
            "下午 3–5 点强斜阳", 2.0f, "fan_ho_noir", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.62f, 0.56f
        ),
        ShootingTemplate(
            "street_neon_depth", "霓虹暗巷", StyleDomain.STREET,
            "冷暖青橙霓虹 · 雨后反光电影纵深",
            "压低机位贴近湿润路面，让街道霓虹沿纵深线条向中心汇聚",
            "1x 低角度顺着街道中心线取景，雨后地面倒影加分翻倍",
            "轻降 -0.4 EV 守住灯牌高光不泛白，保留暗巷深邃质感",
            "两侧招牌形成对称引导线，远处撑伞行人成为视觉落点",
            "入夜霓虹 · 雨夜街头", 1.0f, "blade_runner_2049", ShootingMode.SMART_HDR, null, AspectRatioMode.XPAN_65X24, 0.50f, 0.54f
        ),
        ShootingTemplate(
            "street_frame_portal", "门窗框景", StyleDomain.STREET,
            "门廊拱门天然画框 · 视线强聚焦",
            "透过门洞或窗框向内取景，将核心主体稳稳套进画框中心",
            "1x 稍微靠近外框边缘让框体略带微暗，突出框内明亮世界",
            "由暗处拍向亮处最易形成高对比画框，对框内主体点按测光",
            "确保外框横竖端正不倾斜，主体出现在框内留白最干净的位置",
            "拱廊通道 · 窗口咖啡馆", 1.0f, "ricoh_gr_positive", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "street_motion_trail", "慢门流影", StyleDomain.STREET,
            "建筑静止 · 穿梭人流化作动感拖影",
            "双手肘夹紧躯干稳持 1–2 秒，定格静建筑与流动人影反差",
            "找栏杆或墙面轻靠稳住手机，选择人流横向穿过的斑马线或地铁口",
            "傍晚或室内暗光下快门拖影更顺滑，避免正午烈日过曝",
            "画面中必须有一个静止参照物（建筑/路牌/站立者）衬托流动感",
            "傍晚街头 · 地铁站台", 1.0f, "fuji_classic_neg", ShootingMode.LONG_EXPOSURE, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "street_lone_silhouette", "极简剪影", StyleDomain.STREET,
            "高光测光压暗 · 干净人形轮廓",
            "对明亮背景点按并下拉曝光，只保留极简利落的人物轮廓",
            "2x 低角度仰拍避开地面杂物，让人物全身轮廓完整落入亮背景中",
            "点击最亮天空或反光墙面测光并压低 -1.0 EV，暗部纯黑无噪点",
            "选择骑车、撑伞、迈步等轮廓辨识度高的姿态，避免人物重叠粘连",
            "强逆光墙面 · 夕阳高台", 2.0f, "leica_mono_hc", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.64f, 0.62f
        ),

        // 4. 建筑与夜景 (6)
        ShootingTemplate(
            "arch_strict_symmetry", "中轴对称", StyleDomain.ARCHITECTURE,
            "正面平视 0° 水平 · 仪式感镜像秩序",
            "移步站正建筑中轴线，盯紧 0.0° 水平仪令左右严丝合缝",
            "1x 正面平视不歪斜，宁可左右多挪半步也要让中心线绝对笔直",
            "柔和阴天或正面均光最能凸显对称质感，避免一侧强阴影破坏平衡",
            "将大门、穹顶或走廊尽头稳稳压在画面中心落位点",
            "柔和晴阴 · 博物馆/走廊", 1.0f, "wes_pastel", ShootingMode.PHOTO, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "arch_modern_grid", "几何秩序", StyleDomain.ARCHITECTURE,
            "立面窗格重复韵律 · 冷静极简高级感",
            "切 2x~3x 消除仰拍畸变，保持立面横竖线条端正克制",
            "站在建筑对面拉开距离，用 2x~3x 长焦截取最具韵律的局部立面",
            "晴朗斜阳会在窗格与百叶间投下极具节奏感的几何阴影",
            "剔除天空和地面杂乱元素，让建筑几何阵列表面铺满整幅画面",
            "晴天斜阳 · 现代美术馆", 2.0f, "glacier_swiss_blue", ShootingMode.PHOTO, null, AspectRatioMode.FULL, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "arch_low_angle_sky", "仰拍天际", StyleDomain.ARCHITECTURE,
            "0.5x 贴底仰拍 · 建筑棱角凌厉切天",
            "贴近建筑底部切 0.5x 仰拍，让建筑棱角凌厉刺入蓝天",
            "0.5x 超广角紧贴外墙或转角向上 60° 仰拍，最大化拔高透视张力",
            "晴空蓝天或干净白墙云层下，建筑轮廓对比度最为犀利",
            "让建筑外缘从底角斜切入画，上方留出 40%–50% 纯净天空呼吸",
            "晴朗蓝天 · 现代摩天楼", 0.5f, "shinkai_sky", ShootingMode.PHOTO, null, AspectRatioMode.FULL, 0.38f, 0.62f
        ),
        ShootingTemplate(
            "arch_blue_hour_reflect", "蓝调倒影", StyleDomain.ARCHITECTURE,
            "日落后 15 分钟蓝调 · 玻璃水面镜像",
            "手机倒置贴近水面或雨后地面，定格蓝调天空与暖灯镜像",
            "将手机倒拿让镜头距地面/水面仅 2cm，倒影瞬间清晰完整",
            "日落后 15 分钟蓝调与室内暖灯色温形成顶级冷暖撞色",
            "开启智能 HDR 压住灯箱高光，保持 0.0° 水平令倒影上下呼应",
            "日落后 15 分钟 · 雨后夜地", 1.0f, "leica_eternal", ShootingMode.SMART_HDR, null, AspectRatioMode.WIDE_16X9, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "arch_spiral_depth", "旋转纵深", StyleDomain.ARCHITECTURE,
            "旋转楼梯与穹顶 · 极强中心吸附力",
            "垂直俯拍或仰拍对齐楼梯井中心，让回旋线条向内收束",
            "0.5x 超广角贴近扶手居中对准漩涡中心（注意握稳防滑落）",
            "顶部天窗自然洒下的明暗渐变最能强化空间深度",
            "尽量将漩涡最深处放在画面中心或黄金偏侧点，线条越纯净越高级",
            "美术馆旋梯 · 天窗穹顶", 0.5f, "silver_minimal", ShootingMode.PHOTO, null, AspectRatioMode.FULL, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "arch_city_nightscape", "璀璨夜景", StyleDomain.ARCHITECTURE,
            "压高光保暗部 · 通透无噪城市天际",
            "稳持机身并轻降 -0.3 EV 守住高光灯火，交由智能 HDR 合成",
            "1x~2x 寻找高处观景台、江边或过街天桥，轻靠栏杆提升稳定性",
            "轻降曝光避免大片灯光惨白溢出，暗部自动启动高 ISO 降噪",
            "建筑群底缘保持水平，车流丰富时也可一键切入慢门模式",
            "入夜城市天际 · 江畔夜景", 1.0f, "teal_orange_cinema", ShootingMode.SMART_HDR, null, AspectRatioMode.XPAN_65X24, 0.50f, 0.56f
        ),

        // 5. 静物与美食 (5)
        ShootingTemplate(
            "still_flatlay_table", "桌面俯拍", StyleDomain.STILL_LIFE,
            "垂直 90° 平行桌面 · 杂志平面美学",
            "垂直向下对齐中央俯拍双十字靶心，清理桌角多余杂物",
            "1x~1.5x 垂直正对桌面，手臂伸直避免身体遮挡头顶光线投下阴影",
            "窗边自然侧光最佳，避开正上方刺眼射灯造成餐具死硬反光",
            "主器物居中或呈三角错落排布，边缘器物可适度出画增强延伸感",
            "靠窗桌面 · 咖啡馆桌拍", 1.0f, "morandi_muted", ShootingMode.PHOTO, null, AspectRatioMode.SQUARE_1X1, 0.50f, 0.50f
        ),
        ShootingTemplate(
            "still_warm_food", "侧光美食", StyleDomain.STILL_LIFE,
            "45° 经典食客视角 · 2x 质感拉满",
            "切 2x 以 45° 俯角贴近主菜，用柔和虚化剥离背景杂物",
            "2x 焦段距离主菜约 35–45cm，45° 俯角兼顾菜品高度与盘面层次",
            "让窗户位于食物侧后方（侧逆光），能瞬间点亮汤汁与拉花油润光泽",
            "焦点牢牢锁在最诱人的前排纹理上，后方配菜自然化作奶油虚化",
            "窗边侧逆光 · 餐厅暖光", 2.0f, "kodak_gold_200", ShootingMode.APERTURE, AperturePreset.F20, AspectRatioMode.FULL, 0.50f, 0.54f
        ),
        ShootingTemplate(
            "still_minimal_object", "极简器物", StyleDomain.STILL_LIFE,
            "剥离干扰 · 放大器物材质雕塑感",
            "把单一器物移至焦点，确保四周背景纯净无多余线条干扰",
            "2x~3x 齐物平视拍摄，最能还原器物优雅端庄的真实比例",
            "单一方向柔光勾勒柔和明暗面，高光反射克制不刺眼",
            "四周留出充足纯净空白，让观者注意力 100% 落在质感本身",
            "纯色墙面 · 柔和窗光", 2.0f, "hasselblad_natural", ShootingMode.PHOTO, null, AspectRatioMode.SQUARE_1X1, 0.50f, 0.52f
        ),
        ShootingTemplate(
            "still_coffee_sunbeam", "咖啡光影", StyleDomain.STILL_LIFE,
            "午后斜阳长影 · 慵懒胶片呼吸感",
            "把咖啡杯与拉长的桌面斜影一并收进画面，微降 EV 保高光",
            "1.5x~2x 略微侧身低角度拍摄，将玻璃杯折射光斑完整纳入镜头",
            "点击亮部桌面轻拉 -0.4 EV，木纹质感与拉长阴影瞬间深邃",
            "主体咖啡杯偏放一侧，留出另一侧承载修长光影与窗花斑驳",
            "午后 3–5 点窗边斜阳", 2.0f, "warm_oil_film", ShootingMode.PHOTO, null, AspectRatioMode.LEICA_3X2, 0.36f, 0.56f
        ),
        ShootingTemplate(
            "still_botanical_closeup", "花卉微距", StyleDomain.STILL_LIFE,
            "2x 浅景深 · 花瓣脉络通透干净",
            "切 2x 靠近主花朵，寻找深色暗背景让花瓣晶莹发光",
            "2x 焦段距花约 25–35cm，寻找单一挺立的花枝避免重叠杂乱",
            "逆光或侧逆光穿透花瓣最具剔透感，阴天柔光色彩最还原",
            "花蕊对齐目标锚点，花茎从底角斜切入画更具东方雅韵",
            "清晨露珠 · 树荫逆光", 2.0f, "fuji_pro_400h", ShootingMode.APERTURE, AperturePreset.F20, AspectRatioMode.FULL, 0.62f, 0.42f
        ),

        // 6. 生态与萌宠 (5)
        ShootingTemplate(
            "animal_eye_level", "平视萌宠", StyleDomain.ANIMAL,
            "放低机位齐眼平视 · 瞬间拍出灵动眼神",
            "蹲低把手机降至宠物眼睛高度，让清澈双眸落入目标圆环",
            "切 1.5x~2x 蹲下或贴地拍摄，告别俯拍显头大身短",
            "顺着窗户自然光拍摄，能点亮宠物湿润瞳孔里迷人的眼神光",
            "耳朵完整入画不裁切，眼神看向的方向留出适度呼吸空间",
            "室内窗边 · 户外草坪", 2.0f, "kodak_portra_400", ShootingMode.APERTURE, AperturePreset.F20, AspectRatioMode.FULL, 0.50f, 0.40f
        ),
        ShootingTemplate(
            "animal_backlit_fur", "逆光绒毛", StyleDomain.ANIMAL,
            "夕阳金边毛发 · 治愈系电影发光感",
            "让阳光从宠物侧后方洒落，给蓬松毛发镶上一圈金色光晕",
            "2x 低机位寻找背光深色草地或树荫作背景，毛发光边立现",
            "轻提 +0.3 EV 保住暗部面部细节，毛发边缘自然透亮不死白",
            "宠物落左/右 1/3 位置，留出大片逆光斑驳散景烘托温暖氛围",
            "傍晚草坪 · 逆光窗台", 2.0f, "kodak_gold_200", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.LEICA_3X2, 0.36f, 0.50f
        ),
        ShootingTemplate(
            "animal_action_burst", "动态抓拍", StyleDomain.ANIMAL,
            "AI 连拍自动选帧 · 定格跃动腾空瞬间",
            "开启 AI 连拍，提前对奔跑前方留出空白，自动挑出最清晰一帧",
            "1x~2x 低角度蹲守奔跑路径前方，随动物移动平稳跟摇机身",
            "户外明亮自然光保证高速快门冻结飞溅水花与毛发动态",
            "奔跑方向前方必须留出 60% 空间，避免宠物撞框显局促",
            "晴天草坪 · 公园奔跑", 1.0f, "kodak_ektar_100", ShootingMode.BURST, null, AspectRatioMode.LEICA_3X2, 0.34f, 0.54f
        ),
        ShootingTemplate(
            "animal_wild_space", "林间生灵", StyleDomain.ANIMAL,
            "长焦远距不惊扰 · 自然生态大片",
            "切 3x~5x 远距轻拍，让树影花枝自然形成前景虚化画框",
            "保持安静用 3x~5x 长焦压缩远景，肘部贴紧身体防长焦手抖",
            "清晨斜阳穿透林间最能突出羽翼与皮毛细腻层次",
            "生灵落黄金偏侧点，保留树枝延伸方向与林间静谧留白",
            "清晨林间 · 公园湖畔", 3.0f, "fuji_provia", ShootingMode.PHOTO, null, AspectRatioMode.WIDE_16X9, 0.36f, 0.48f
        ),
        ShootingTemplate(
            "animal_bokeh_closeup", "柔焦特写", StyleDomain.ANIMAL,
            "f/1.4 物理景深 · 湿润双眸奶油虚化",
            "2x 轻声呼唤吸引目光，用大光圈牢牢聚焦清澈双眸",
            "2x 焦段距宠物面部约 50cm，拿小零食举在镜头正上方吸引看镜头",
            "正面柔和散射光能让宠物瞳孔清澈发亮，避免暗光强闪光灯",
            "耳朵完整保留不裁切，让双眼精准落入中上目标圆环",
            "室内窗边 · 柔光客厅", 2.0f, "fuji_pro_400h", ShootingMode.APERTURE, AperturePreset.F14, AspectRatioMode.FULL, 0.50f, 0.40f
        )
    )

    val defaultTemplate: ShootingTemplate = byId("still_minimal_object") ?: allTemplates.first()

    fun byId(id: String): ShootingTemplate? = allTemplates.firstOrNull { it.id == id }

    fun inDomain(domain: StyleDomain): List<ShootingTemplate> = allTemplates.filter { it.domain == domain }

    /**
     * 冰芯 2.0 精准多源路由（带强室内/桌面互斥门控，绝不把白纸/书桌误判为霞光天幕）
     */
    fun matchBestTemplate(
        tags: Set<String>,
        hasPerson: Boolean,
        hasAnimal: Boolean,
        isTopDown: Boolean
    ): ShootingTemplate {
        if (isTopDown) return byId("still_flatlay_table") ?: defaultTemplate
        if (hasAnimal || tags.contains("cat") || tags.contains("dog") || tags.contains("bird")) {
            return if (tags.contains("bird")) byId("animal_wild_space") ?: defaultTemplate
            else byId("animal_eye_level") ?: defaultTemplate
        }
        if (hasPerson) {
            return if (tags.contains("street") || tags.contains("urban")) {
                byId("portrait_environment") ?: defaultTemplate
            } else {
                byId("portrait_classic_sidelight") ?: defaultTemplate
            }
        }
        if (tags.contains("food") || tags.contains("drink") || tags.contains("coffee")) {
            return byId("still_warm_food") ?: defaultTemplate
        }
        val isIndoor = tags.contains("indoor") || tags.contains("desk") || tags.contains("paper") || tags.contains("object")
        if (isIndoor) {
            return if (tags.contains("paper") || tags.contains("desk")) {
                byId("still_flatlay_table") ?: defaultTemplate
            } else {
                byId("still_minimal_object") ?: defaultTemplate
            }
        }
        if (tags.contains("mountain")) return byId("landscape_mountain_depth") ?: defaultTemplate
        if (tags.contains("water") || tags.contains("sea") || tags.contains("lake")) {
            return byId("landscape_minimal_sea") ?: defaultTemplate
        }
        if (tags.contains("sunset")) return byId("landscape_sunset_sky") ?: defaultTemplate
        if (tags.contains("night") || tags.contains("neon")) return byId("arch_city_nightscape") ?: defaultTemplate
        if (tags.contains("architecture") || tags.contains("building")) return byId("arch_modern_grid") ?: defaultTemplate
        if (tags.contains("street") || tags.contains("vehicle")) return byId("street_decisive_moment") ?: defaultTemplate
        if (tags.contains("flower") || tags.contains("plant")) return byId("still_botanical_closeup") ?: defaultTemplate
        return defaultTemplate
    }
}
