package com.gs.guanzhen.core

import android.graphics.RectF

enum class AspectRatioMode(val label: String, val badgeSubtitle: String) {
    FULL("4:3", "4:3 FULL"),
    LEICA_3X2("3:2", "3:2 LEICA"),
    WIDE_16X9("16:9", "16:9 HD"),
    SQUARE_1X1("1:1", "1:1 6×6"),
    XPAN_65X24("65:24", "65:24 XPAN"),
    CINEMA_239("2.39:1", "2.39 SCOPE");

    fun targetRatio(isLandscape: Boolean): Float? = when (this) {
        FULL -> null
        LEICA_3X2 -> if (isLandscape) 3f / 2f else 2f / 3f
        WIDE_16X9 -> if (isLandscape) 16f / 9f else 9f / 16f
        SQUARE_1X1 -> 1f
        XPAN_65X24 -> 65f / 24f
        CINEMA_239 -> 2.39f
    }

    fun next(): AspectRatioMode {
        val all = entries
        return all[(ordinal + 1) % all.size]
    }
}

enum class ShootingMode(val titleZh: String, val titleEn: String) {
    PHOTO("照片", "Photo"),
    SMART_HDR("智能 HDR", "Smart HDR"),
    APERTURE("大光圈", "Aperture"),
    LONG_EXPOSURE("慢门", "Slow"),
    BURST("AI 连拍", "AI Burst")
}

enum class AperturePreset(val label: String, val blurRadius: Float) {
    F10("f/1.0", 26f),
    F14("f/1.4", 20f),
    F20("f/2.0", 15f),
    F28("f/2.8", 11f),
    F40("f/4.0", 7f),
    F56("f/5.6", 4f)
}

enum class FlashState { AUTO, ON, OFF }

enum class WatermarkStyle(val titleZh: String) {
    NONE("无水印"),
    LEICA_BAR("徕卡极简白底"),
    POLAROID("宝丽来艺术画框"),
    GALLERY_DARK("暗夜画廊铭牌"),
    MINIMAL_CORNER("微光角标")
}

enum class PerformanceMode(val titleZh: String, val subtitle: String) {
    EXTREME("极致满血", "旗舰清凉态 YOLO11x + 65³ 实时 LUT"),
    BALANCED("冰芯均衡", "默认推荐 · YOLO11m/n 错峰冰凉 60fps"),
    COOL("冷静省电", "轻轨低功耗 · 持久外拍")
}

enum class AIModelTrack(val label: String) {
    LITE("清凉轻轨"),
    PRO("旗舰均衡轨"),
    ULTRA("超旗舰满血轨")
}

data class FilmOpticsSettings(
    val lutIntensity: Float = 0.88f,
    val grainAmount: Float = 0.14f,
    val halationAmount: Float = 0.12f,
    val vignetteAmount: Float = 0.16f,
    val warmthShift: Float = 0.0f
)

data class HorizonStatus(
    val rollDegrees: Float = 0f,
    val isLevel: Boolean = true,
    val isTopDown: Boolean = false,
    val topDownOffsetX: Float = 0f,
    val topDownOffsetY: Float = 0f
)

data class DetectedSubject(
    val label: String,
    val zhLabel: String,
    val confidence: Float,
    val box: RectF, // Normalized [0,1]x[0,1] screen coordinates
    val anchorX: Float,
    val anchorY: Float,
    val isPerson: Boolean = false,
    val isAnimal: Boolean = false,
    val isBackgroundFurniture: Boolean = false
)

data class CompositionFeedback(
    val activeTemplate: ShootingTemplate = TemplateLibrary.defaultTemplate,
    val isAutoMatched: Boolean = true,
    val score: Int = 78,
    val isOptimal: Boolean = false,
    val primaryHint: String = "稳持机身，寻找画面主体",
    val sceneTags: List<String> = emptyList(),
    val subjectBox: RectF? = null,
    val subjectLabel: String? = null,
    val subjectAnchorX: Float? = null,
    val subjectAnchorY: Float? = null,
    val targetAnchorX: Float? = null,
    val targetAnchorY: Float? = null,
    val isTargetLocked: Boolean = false,
    val horizon: HorizonStatus = HorizonStatus()
)

data class OpticalTelemetry(
    val focalMM: Int = 24,
    val iso: Int = 100,
    val shutterLabel: String = "1/120s",
    val apertureLabel: String = "f/1.8",
    val exposureBias: Float = 0f
)

data class CapturedPhotoItem(
    val id: String,
    val uriString: String,
    val filePath: String,
    val templateName: String,
    val lutName: String,
    val score: Int,
    val critique: String,
    val exifSummary: String,
    val timestamp: Long
)

data class FilmLUTDescriptor(
    val id: String,
    val name: String,
    val category: String
)

object FilmLUTCatalog {
    const val NATURAL_ID = "natural"

    val allLUTs: List<FilmLUTDescriptor> = listOf(
        FilmLUTDescriptor(NATURAL_ID, "原片自然", "基础"),
        FilmLUTDescriptor("fuji_classic_chrome", "富士 Classic Chrome", "胶片"),
        FilmLUTDescriptor("kodak_portra_400", "柯达 Portra 400", "人像"),
        FilmLUTDescriptor("kodak_gold_200", "柯达 Gold 200", "胶片"),
        FilmLUTDescriptor("fuji_classic_neg", "富士 Classic Neg", "街拍"),
        FilmLUTDescriptor("fuji_pro_400h", "富士 Pro 400H", "日系"),
        FilmLUTDescriptor("fuji_velvia", "富士 Velvia 50", "风景"),
        FilmLUTDescriptor("fuji_provia", "富士 Provia 100F", "自然"),
        FilmLUTDescriptor("fuji_eterna", "富士 Eterna 电影", "电影"),
        FilmLUTDescriptor("fuji_acros_100", "富士 Acros 100 黑白", "黑白"),
        FilmLUTDescriptor("leica_chrome", "徕卡鲜艳 Chrome", "德味"),
        FilmLUTDescriptor("leica_eternal", "徕卡永恒蓝调", "德味"),
        FilmLUTDescriptor("leica_mono_hc", "徕卡高反差黑白", "黑白"),
        FilmLUTDescriptor("leica_q_bw_selenium", "徕卡硒调黑白", "黑白"),
        FilmLUTDescriptor("ricoh_gr_positive", "理光 GR 正片", "街拍"),
        FilmLUTDescriptor("hasselblad_natural", "哈苏自然色彩", "自然"),
        FilmLUTDescriptor("cinestill_800t", "CineStill 800T 夜景", "夜景"),
        FilmLUTDescriptor("teal_orange_cinema", "青橙电影感", "电影"),
        FilmLUTDescriptor("blade_runner_2049", "银翼 2049 霓虹", "电影"),
        FilmLUTDescriptor("dune_desert_gold", "沙丘鎏金", "电影"),
        FilmLUTDescriptor("oppenheimer_imax", "IMAX 胶片纪实", "电影"),
        FilmLUTDescriptor("wong_kar_wai", "港风墨绿暗调", "电影"),
        FilmLUTDescriptor("amelie_paris", "巴黎暖绿影调", "电影"),
        FilmLUTDescriptor("wes_pastel", "糖果马卡龙对称", "艺术"),
        FilmLUTDescriptor("morandi_muted", "莫兰迪低饱和", "静物"),
        FilmLUTDescriptor("japanese_airy", "空气感日系清透", "日系"),
        FilmLUTDescriptor("glacier_swiss_blue", "瑞士冰川冷蓝", "极简"),
        FilmLUTDescriptor("nordic_epic", "北欧冷峻史诗", "风景"),
        FilmLUTDescriptor("shinkai_sky", "动漫晴空青蓝", "风景"),
        FilmLUTDescriptor("coastal_vivid", "海岸通透青蓝", "风景"),
        FilmLUTDescriptor("turner_gold", "霞光鎏金暖调", "风景"),
        FilmLUTDescriptor("ink_wash", "东方水墨青岚", "风景"),
        FilmLUTDescriptor("kenna_mist", "极简海雾静谧", "风景"),
        FilmLUTDescriptor("warm_oil_film", "暖调油画胶片", "人像"),
        FilmLUTDescriptor("kodachrome_64", "柯达克罗姆 64", "胶片"),
        FilmLUTDescriptor("kodak_portra_800", "柯达 Portra 800", "人像"),
        FilmLUTDescriptor("kodak_ektar_100", "柯达 Ektar 100", "生态"),
        FilmLUTDescriptor("kodak_tri_x", "柯达 Tri-X 400", "黑白"),
        FilmLUTDescriptor("ilford_hp5", "伊尔福 HP5 纪实", "黑白"),
        FilmLUTDescriptor("agfa_vista_400", "爱克发 Vista 400", "胶片"),
        FilmLUTDescriptor("polaroid_sx70", "宝丽来 SX-70 复古", "胶片"),
        FilmLUTDescriptor("adams_noir", "区域曝光黑白", "黑白"),
        FilmLUTDescriptor("fan_ho_noir", "戏剧光影金黑", "黑白"),
        FilmLUTDescriptor("silver_minimal", "银盐极简灰调", "黑白"),
        FilmLUTDescriptor("moriyama_daido_grain", "粗颗粒高反差", "黑白"),
        FilmLUTDescriptor("saul_leiter_rain", "雨窗暖红诗意", "街拍"),
        FilmLUTDescriptor("eggleton_americana", "美式浓郁色彩", "街拍"),
        FilmLUTDescriptor("vivian_maier_street", "复古纪实街拍", "街拍"),
        FilmLUTDescriptor("steve_mccurry_vivid", "人文高饱和纪实", "人文")
    )

    fun byId(id: String?): FilmLUTDescriptor =
        allLUTs.firstOrNull { it.id == id } ?: allLUTs.first()
}
