import Foundation

/// 32 套专业电影/胶片 33×33×33 3D LUT 目录（涵盖徕卡、富士、柯达、哈苏、理光、王家卫与世界摄影大师影调）
struct FilmLUTPreset: Identifiable, Equatable, Codable, Hashable {
    let id: String
    let zhName: String
    let enName: String
    let jaName: String
    let category: LUTCategory
    let fileName: String // Bundle 内 <fileName>.gslut
    let swatchR: Double
    let swatchG: Double
    let swatchB: Double
    let isMonochrome: Bool
    let previewSaturation: Double
    let previewContrast: Double
    let previewBrightness: Double
    let tintR: Double
    let tintG: Double
    let tintB: Double
    let tintOpacity: Double

    var localizedName: String {
        switch LocalizationManager.shared.lang {
        case .zh: return zhName
        case .en: return enName
        case .ja: return jaName
        }
    }
}

enum LUTCategory: String, CaseIterable, Identifiable, Codable {
    case film = "film"
    case cinema = "cinema"
    case mono = "mono"
    case master = "master"

    var id: String { rawValue }

    var localizedTitle: String {
        let loc = LocalizationManager.shared
        switch self {
        case .film: return loc.t("经典胶片", en: "Film Stocks", ja: "フィルム")
        case .cinema: return loc.t("电影美学", en: "Cinema", ja: "シネマ")
        case .mono: return loc.t("大师黑白", en: "Monochrome", ja: "モノクロ")
        case .master: return loc.t("名家影调", en: "Masters", ja: "巨匠トーン")
        }
    }
}

enum FilmLUTLibrary {
    static let naturalID = "natural"

    static let allLUTs: [FilmLUTPreset] = [
        // 经典胶片（富士 / 柯达 / 徕卡 / 哈苏 / 理光）
        FilmLUTPreset(id: "fuji_classic_chrome", zhName: "富士 Classic Chrome", enName: "Classic Chrome", jaName: "クラシッククローム", category: .film, fileName: "fuji_classic_chrome", swatchR: 0.42, swatchG: 0.56, swatchB: 0.62, isMonochrome: false, previewSaturation: 0.84, previewContrast: 1.14, previewBrightness: -0.01, tintR: 0.35, tintG: 0.52, tintB: 0.58, tintOpacity: 0.16),
        FilmLUTPreset(id: "fuji_classic_neg", zhName: "富士 Classic Neg", enName: "Classic Neg", jaName: "クラシックネガ", category: .film, fileName: "fuji_classic_neg", swatchR: 0.72, swatchG: 0.48, swatchB: 0.36, isMonochrome: false, previewSaturation: 0.96, previewContrast: 1.18, previewBrightness: -0.01, tintR: 0.76, tintG: 0.48, tintB: 0.34, tintOpacity: 0.17),
        FilmLUTPreset(id: "fuji_eterna", zhName: "富士 Eterna 电影", enName: "Fuji Eterna", jaName: "エテルナ", category: .film, fileName: "fuji_eterna", swatchR: 0.48, swatchG: 0.58, swatchB: 0.60, isMonochrome: false, previewSaturation: 0.78, previewContrast: 0.96, previewBrightness: 0.02, tintR: 0.40, tintG: 0.54, tintB: 0.58, tintOpacity: 0.15),
        FilmLUTPreset(id: "fuji_provia", zhName: "富士 Provia 标准", enName: "Fuji Provia", jaName: "プロビア", category: .film, fileName: "fuji_provia", swatchR: 0.38, swatchG: 0.64, swatchB: 0.82, isMonochrome: false, previewSaturation: 1.10, previewContrast: 1.08, previewBrightness: 0.0, tintR: 0.30, tintG: 0.55, tintB: 0.82, tintOpacity: 0.10),
        FilmLUTPreset(id: "fuji_velvia", zhName: "富士 Velvia 鲜艳", enName: "Fuji Velvia", jaName: "ベルビア", category: .film, fileName: "fuji_velvia", swatchR: 0.88, swatchG: 0.38, swatchB: 0.52, isMonochrome: false, previewSaturation: 1.28, previewContrast: 1.18, previewBrightness: 0.0, tintR: 0.84, tintG: 0.40, tintB: 0.55, tintOpacity: 0.14),
        FilmLUTPreset(id: "kodak_portra_400", zhName: "柯达 Portra 400", enName: "Portra 400", jaName: "ポートラ 400", category: .film, fileName: "kodak_portra_400", swatchR: 0.88, swatchG: 0.72, swatchB: 0.54, isMonochrome: false, previewSaturation: 0.96, previewContrast: 1.04, previewBrightness: 0.02, tintR: 0.90, tintG: 0.72, tintB: 0.50, tintOpacity: 0.16),
        FilmLUTPreset(id: "kodak_gold_200", zhName: "柯达 Gold 200", enName: "Kodak Gold 200", jaName: "コダック Gold", category: .film, fileName: "kodak_gold_200", swatchR: 0.94, swatchG: 0.70, swatchB: 0.34, isMonochrome: false, previewSaturation: 1.14, previewContrast: 1.10, previewBrightness: 0.01, tintR: 0.96, tintG: 0.70, tintB: 0.30, tintOpacity: 0.19),
        FilmLUTPreset(id: "kodachrome_64", zhName: "柯达克罗姆 64", enName: "Kodachrome 64", jaName: "コダクローム 64", category: .film, fileName: "kodachrome_64", swatchR: 0.88, swatchG: 0.50, swatchB: 0.30, isMonochrome: false, previewSaturation: 1.16, previewContrast: 1.16, previewBrightness: -0.01, tintR: 0.92, tintG: 0.52, tintB: 0.28, tintOpacity: 0.18),
        FilmLUTPreset(id: "leica_chrome", zhName: "徕卡德味 Chrome", enName: "Leica Chrome", jaName: "ライカ クローム", category: .film, fileName: "leica_chrome", swatchR: 0.34, swatchG: 0.48, swatchB: 0.62, isMonochrome: false, previewSaturation: 0.92, previewContrast: 1.16, previewBrightness: -0.02, tintR: 0.32, tintG: 0.46, tintB: 0.60, tintOpacity: 0.15),
        FilmLUTPreset(id: "leica_eternal", zhName: "徕卡永恒蓝调", enName: "Leica Eternal", jaName: "ライカ エターナル", category: .film, fileName: "leica_eternal", swatchR: 0.42, swatchG: 0.52, swatchB: 0.66, isMonochrome: false, previewSaturation: 0.88, previewContrast: 1.12, previewBrightness: -0.01, tintR: 0.42, tintG: 0.52, tintB: 0.68, tintOpacity: 0.14),
        FilmLUTPreset(id: "hasselblad_natural", zhName: "哈苏自然色彩", enName: "Hasselblad HNCS", jaName: "ハッセルブラッド", category: .film, fileName: "hasselblad_natural", swatchR: 0.62, swatchG: 0.68, swatchB: 0.74, isMonochrome: false, previewSaturation: 1.04, previewContrast: 1.08, previewBrightness: 0.0, tintR: 0.65, tintG: 0.68, tintB: 0.72, tintOpacity: 0.08),
        FilmLUTPreset(id: "ricoh_gr_positive", zhName: "理光 GR 正片", enName: "GR Positive Film", jaName: "GR ポジフィルム", category: .film, fileName: "ricoh_gr_positive", swatchR: 0.28, swatchG: 0.58, swatchB: 0.66, isMonochrome: false, previewSaturation: 1.15, previewContrast: 1.22, previewBrightness: -0.02, tintR: 0.24, tintG: 0.52, tintB: 0.64, tintOpacity: 0.16),

        // 电影美学
        FilmLUTPreset(id: "cinestill_800t", zhName: "CineStill 800T 霓虹", enName: "CineStill 800T", jaName: "シネスチル 800T", category: .cinema, fileName: "cinestill_800t", swatchR: 0.22, swatchG: 0.62, swatchB: 0.86, isMonochrome: false, previewSaturation: 1.12, previewContrast: 1.16, previewBrightness: -0.01, tintR: 0.18, tintG: 0.58, tintB: 0.88, tintOpacity: 0.22),
        FilmLUTPreset(id: "wong_kar_wai", zhName: "王家卫港风青绿", enName: "Wong Kar-wai", jaName: "ウォン・カーウァイ", category: .cinema, fileName: "wong_kar_wai", swatchR: 0.18, swatchG: 0.68, swatchB: 0.52, isMonochrome: false, previewSaturation: 1.14, previewContrast: 1.16, previewBrightness: -0.02, tintR: 0.16, tintG: 0.70, tintB: 0.48, tintOpacity: 0.22),
        FilmLUTPreset(id: "teal_orange_cinema", zhName: "好莱坞青橙大片", enName: "Teal & Orange", jaName: "ティール＆オレンジ", category: .cinema, fileName: "teal_orange_cinema", swatchR: 0.26, swatchG: 0.66, swatchB: 0.68, isMonochrome: false, previewSaturation: 1.08, previewContrast: 1.16, previewBrightness: -0.02, tintR: 0.20, tintG: 0.62, tintB: 0.66, tintOpacity: 0.18),
        FilmLUTPreset(id: "glacier_swiss_blue", zhName: "GS 冰川瑞士蓝", enName: "GS Glacier Blue", jaName: "GS グレイシャー", category: .cinema, fileName: "glacier_swiss_blue", swatchR: 0.44, swatchG: 0.78, swatchB: 0.98, isMonochrome: false, previewSaturation: 0.92, previewContrast: 1.12, previewBrightness: 0.01, tintR: 0.36, tintG: 0.76, tintB: 0.98, tintOpacity: 0.18),
        FilmLUTPreset(id: "wes_pastel", zhName: "韦斯安德森粉彩", enName: "Wes Pastel", jaName: "ウェス・パステル", category: .cinema, fileName: "wes_pastel", swatchR: 0.94, swatchG: 0.72, swatchB: 0.68, isMonochrome: false, previewSaturation: 1.14, previewContrast: 0.98, previewBrightness: 0.04, tintR: 0.96, tintG: 0.70, tintB: 0.66, tintOpacity: 0.20),
        FilmLUTPreset(id: "shinkai_sky", zhName: "新海诚晴空蓝", enName: "Shinkai Sky", jaName: "新海スカイブルー", category: .cinema, fileName: "shinkai_sky", swatchR: 0.30, swatchG: 0.68, swatchB: 0.98, isMonochrome: false, previewSaturation: 1.24, previewContrast: 1.12, previewBrightness: 0.03, tintR: 0.25, tintG: 0.66, tintB: 0.98, tintOpacity: 0.18),

        // 大师黑白
        FilmLUTPreset(id: "leica_mono_hc", zhName: "徕卡 Monochrom 高反差", enName: "Leica Monochrom", jaName: "ライカ モノクローム", category: .mono, fileName: "leica_mono_hc", swatchR: 0.20, swatchG: 0.20, swatchB: 0.22, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.34, previewBrightness: -0.01, tintR: 0.0, tintG: 0.0, tintB: 0.0, tintOpacity: 0.10),
        FilmLUTPreset(id: "adams_noir", zhName: "亚当斯区域黑白", enName: "Adams Zone B&W", jaName: "アダムス ゾーンBW", category: .mono, fileName: "adams_noir", swatchR: 0.28, swatchG: 0.28, swatchB: 0.30, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.24, previewBrightness: 0.0, tintR: 0.0, tintG: 0.0, tintB: 0.0, tintOpacity: 0.08),
        FilmLUTPreset(id: "fan_ho_noir", zhName: "何藩戏剧暖黑白", enName: "Fan Ho Noir", jaName: "ファン・ホー ノワール", category: .mono, fileName: "fan_ho_noir", swatchR: 0.42, swatchG: 0.36, swatchB: 0.28, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.32, previewBrightness: -0.04, tintR: 0.35, tintG: 0.25, tintB: 0.15, tintOpacity: 0.16),
        FilmLUTPreset(id: "kodak_tri_x", zhName: "柯达 Tri-X 400", enName: "Kodak Tri-X 400", jaName: "コダック Tri-X", category: .mono, fileName: "kodak_tri_x", swatchR: 0.34, swatchG: 0.34, swatchB: 0.34, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.28, previewBrightness: 0.0, tintR: 0.12, tintG: 0.12, tintB: 0.10, tintOpacity: 0.06),
        FilmLUTPreset(id: "ilford_hp5", zhName: "伊尔福 HP5 柔和", enName: "Ilford HP5", jaName: "イルフォード HP5", category: .mono, fileName: "ilford_hp5", swatchR: 0.56, swatchG: 0.56, swatchB: 0.58, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.12, previewBrightness: 0.02, tintR: 0.5, tintG: 0.5, tintB: 0.52, tintOpacity: 0.04),
        FilmLUTPreset(id: "silver_minimal", zhName: "杉本博司银盐灰", enName: "Sugimoto Silver", jaName: "杉本シルバー", category: .mono, fileName: "silver_minimal", swatchR: 0.68, swatchG: 0.70, swatchB: 0.73, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.06, previewBrightness: 0.03, tintR: 1.0, tintG: 1.0, tintB: 1.0, tintOpacity: 0.04),

        // 世界名家影调
        FilmLUTPreset(id: "ink_wash", zhName: "郎静山东方水墨", enName: "Eastern Ink Wash", jaName: "水墨画トーン", category: .master, fileName: "ink_wash", swatchR: 0.42, swatchG: 0.62, swatchB: 0.60, isMonochrome: false, previewSaturation: 0.30, previewContrast: 1.08, previewBrightness: 0.03, tintR: 0.25, tintG: 0.55, tintB: 0.52, tintOpacity: 0.18),
        FilmLUTPreset(id: "japanese_airy", zhName: "川内伦子日系空气", enName: "Japanese Airy", jaName: "エアリー日本調", category: .master, fileName: "japanese_airy", swatchR: 0.76, swatchG: 0.88, swatchB: 0.94, isMonochrome: false, previewSaturation: 0.86, previewContrast: 0.94, previewBrightness: 0.06, tintR: 0.72, tintG: 0.88, tintB: 0.98, tintOpacity: 0.18),
        FilmLUTPreset(id: "warm_oil_film", zhName: "伦勃朗油画暖调", enName: "Rembrandt Warm", jaName: "レンブラント暖調", category: .master, fileName: "warm_oil_film", swatchR: 0.85, swatchG: 0.66, swatchB: 0.42, isMonochrome: false, previewSaturation: 0.96, previewContrast: 1.12, previewBrightness: -0.02, tintR: 0.88, tintG: 0.66, tintB: 0.38, tintOpacity: 0.18),
        FilmLUTPreset(id: "turner_gold", zhName: "透纳霞光史诗金", enName: "Turner Golden", jaName: "ターナー黄金光", category: .master, fileName: "turner_gold", swatchR: 0.95, swatchG: 0.72, swatchB: 0.34, isMonochrome: false, previewSaturation: 1.18, previewContrast: 1.14, previewBrightness: 0.01, tintR: 0.98, tintG: 0.72, tintB: 0.28, tintOpacity: 0.22),
        FilmLUTPreset(id: "coastal_vivid", zhName: "国家地理海岸蓝", enName: "Coastal Vivid", jaName: "コースタルブルー", category: .master, fileName: "coastal_vivid", swatchR: 0.20, swatchG: 0.66, swatchB: 0.86, isMonochrome: false, previewSaturation: 1.20, previewContrast: 1.12, previewBrightness: 0.01, tintR: 0.18, tintG: 0.62, tintB: 0.85, tintOpacity: 0.12),
        FilmLUTPreset(id: "nordic_epic", zhName: "北欧冰原史诗冷", enName: "Nordic Epic", jaName: "北欧エピック", category: .master, fileName: "nordic_epic", swatchR: 0.36, swatchG: 0.56, swatchB: 0.72, isMonochrome: false, previewSaturation: 0.84, previewContrast: 1.18, previewBrightness: -0.02, tintR: 0.28, tintG: 0.48, tintB: 0.68, tintOpacity: 0.20),
        FilmLUTPreset(id: "kenna_mist", zhName: "肯纳迷雾静谧冷", enName: "Kenna Mist", jaName: "ケナ ミスト", category: .master, fileName: "kenna_mist", swatchR: 0.64, swatchG: 0.74, swatchB: 0.82, isMonochrome: false, previewSaturation: 0.35, previewContrast: 1.04, previewBrightness: 0.03, tintR: 0.60, tintG: 0.74, tintB: 0.84, tintOpacity: 0.18),
        FilmLUTPreset(id: "morandi_muted", zhName: "莫兰迪高级低饱和", enName: "Morandi Muted", jaName: "モランディ静物", category: .master, fileName: "morandi_muted", swatchR: 0.76, swatchG: 0.71, swatchB: 0.65, isMonochrome: false, previewSaturation: 0.65, previewContrast: 0.96, previewBrightness: 0.02, tintR: 0.78, tintG: 0.72, tintB: 0.66, tintOpacity: 0.20),

        // v5.0 新增 16 套世界电影 / 经典胶片 / 名家影调（共 48 套）
        FilmLUTPreset(id: "kodak_portra_800", zhName: "柯达 Portra 800", enName: "Portra 800", jaName: "ポートラ 800", category: .film, fileName: "kodak_portra_800", swatchR: 0.90, swatchG: 0.68, swatchB: 0.46, isMonochrome: false, previewSaturation: 1.04, previewContrast: 1.08, previewBrightness: 0.01, tintR: 0.92, tintG: 0.68, tintB: 0.44, tintOpacity: 0.17),
        FilmLUTPreset(id: "kodak_ektar_100", zhName: "柯达 Ektar 100", enName: "Kodak Ektar 100", jaName: "エクター 100", category: .film, fileName: "kodak_ektar_100", swatchR: 0.86, swatchG: 0.36, swatchB: 0.28, isMonochrome: false, previewSaturation: 1.24, previewContrast: 1.18, previewBrightness: 0.0, tintR: 0.88, tintG: 0.40, tintB: 0.28, tintOpacity: 0.14),
        FilmLUTPreset(id: "fuji_pro_400h", zhName: "富士 Pro 400H 柔青", enName: "Fuji Pro 400H", jaName: "フジ Pro 400H", category: .film, fileName: "fuji_pro_400h", swatchR: 0.62, swatchG: 0.80, swatchB: 0.78, isMonochrome: false, previewSaturation: 0.90, previewContrast: 0.96, previewBrightness: 0.04, tintR: 0.56, tintG: 0.80, tintB: 0.76, tintOpacity: 0.17),
        FilmLUTPreset(id: "fuji_acros_100", zhName: "富士 Acros 100 银盐", enName: "Fuji Acros 100", jaName: "フジ アクロス 100", category: .mono, fileName: "fuji_acros_100", swatchR: 0.30, swatchG: 0.31, swatchB: 0.34, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.26, previewBrightness: 0.0, tintR: 0.15, tintG: 0.16, tintB: 0.20, tintOpacity: 0.06),
        FilmLUTPreset(id: "agfa_vista_400", zhName: "爱克发 Vista 400", enName: "Agfa Vista 400", jaName: "アグファ Vista", category: .film, fileName: "agfa_vista_400", swatchR: 0.88, swatchG: 0.48, swatchB: 0.42, isMonochrome: false, previewSaturation: 1.16, previewContrast: 1.12, previewBrightness: 0.01, tintR: 0.90, tintG: 0.50, tintB: 0.44, tintOpacity: 0.16),
        FilmLUTPreset(id: "polaroid_sx70", zhName: "宝丽来 SX-70 复古", enName: "Polaroid SX-70", jaName: "ポラロイド SX-70", category: .film, fileName: "polaroid_sx70", swatchR: 0.78, swatchG: 0.74, swatchB: 0.56, isMonochrome: false, previewSaturation: 0.84, previewContrast: 1.02, previewBrightness: 0.04, tintR: 0.80, tintG: 0.76, tintB: 0.52, tintOpacity: 0.19),
        FilmLUTPreset(id: "blade_runner_2049", zhName: "银翼杀手 2049 霓橙", enName: "Blade Runner 2049", jaName: "ブレードランナー", category: .cinema, fileName: "blade_runner_2049", swatchR: 0.90, swatchG: 0.54, swatchB: 0.22, isMonochrome: false, previewSaturation: 1.10, previewContrast: 1.22, previewBrightness: -0.02, tintR: 0.92, tintG: 0.52, tintB: 0.20, tintOpacity: 0.22),
        FilmLUTPreset(id: "dune_desert_gold", zhName: "沙丘 IMAX 荒漠金", enName: "Dune Desert Gold", jaName: "デューン砂漠金", category: .cinema, fileName: "dune_desert_gold", swatchR: 0.84, swatchG: 0.68, swatchB: 0.42, isMonochrome: false, previewSaturation: 0.88, previewContrast: 1.16, previewBrightness: 0.0, tintR: 0.88, tintG: 0.70, tintB: 0.40, tintOpacity: 0.20),
        FilmLUTPreset(id: "oppenheimer_imax", zhName: "奥本海默 65mm 胶片", enName: "Oppenheimer 65mm", jaName: "オッペンハイマー", category: .cinema, fileName: "oppenheimer_imax", swatchR: 0.72, swatchG: 0.48, swatchB: 0.34, isMonochrome: false, previewSaturation: 0.88, previewContrast: 1.24, previewBrightness: -0.02, tintR: 0.76, tintG: 0.48, tintB: 0.32, tintOpacity: 0.18),
        FilmLUTPreset(id: "amelie_paris", zhName: "天使爱美丽 巴黎暖绿", enName: "Amelie Paris", jaName: "アメリ パリ", category: .cinema, fileName: "amelie_paris", swatchR: 0.76, swatchG: 0.68, swatchB: 0.28, isMonochrome: false, previewSaturation: 1.20, previewContrast: 1.14, previewBrightness: 0.01, tintR: 0.78, tintG: 0.70, tintB: 0.26, tintOpacity: 0.20),
        FilmLUTPreset(id: "leica_q_bw_selenium", zhName: "徕卡 Q 硒调黑白", enName: "Leica Selenium B&W", jaName: "ライカ セレンBW", category: .mono, fileName: "leica_q_bw_selenium", swatchR: 0.36, swatchG: 0.32, swatchB: 0.38, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.28, previewBrightness: 0.0, tintR: 0.34, tintG: 0.26, tintB: 0.38, tintOpacity: 0.10),
        FilmLUTPreset(id: "moriyama_daido_grain", zhName: "森山大道 极暗街头", enName: "Daido Moriyama", jaName: "森山大道 モノクロ", category: .mono, fileName: "moriyama_daido_grain", swatchR: 0.14, swatchG: 0.14, swatchB: 0.15, isMonochrome: true, previewSaturation: 0.0, previewContrast: 1.46, previewBrightness: -0.04, tintR: 0.0, tintG: 0.0, tintB: 0.0, tintOpacity: 0.14),
        FilmLUTPreset(id: "saul_leiter_rain", zhName: "索尔莱特 雨窗暖影", enName: "Saul Leiter Rain", jaName: "ソール・ライター", category: .master, fileName: "saul_leiter_rain", swatchR: 0.74, swatchG: 0.44, swatchB: 0.38, isMonochrome: false, previewSaturation: 0.94, previewContrast: 1.12, previewBrightness: -0.01, tintR: 0.76, tintG: 0.42, tintB: 0.36, tintOpacity: 0.18),
        FilmLUTPreset(id: "eggleton_americana", zhName: "埃格尔斯顿 美式染料", enName: "Eggleston Dye", jaName: "エグルストン", category: .master, fileName: "eggleton_americana", swatchR: 0.88, swatchG: 0.42, swatchB: 0.32, isMonochrome: false, previewSaturation: 1.22, previewContrast: 1.16, previewBrightness: 0.0, tintR: 0.90, tintG: 0.44, tintB: 0.30, tintOpacity: 0.15),
        FilmLUTPreset(id: "vivian_maier_street", zhName: "薇薇安迈尔 街拍胶卷", enName: "Vivian Maier", jaName: "ヴィヴィアン・マイヤー", category: .master, fileName: "vivian_maier_street", swatchR: 0.56, swatchG: 0.60, swatchB: 0.58, isMonochrome: false, previewSaturation: 0.90, previewContrast: 1.16, previewBrightness: 0.0, tintR: 0.52, tintG: 0.58, tintB: 0.54, tintOpacity: 0.14),
        FilmLUTPreset(id: "steve_mccurry_vivid", zhName: "麦凯瑞 纪实浓彩", enName: "McCurry Vivid", jaName: "マッカリー 濃彩", category: .master, fileName: "steve_mccurry_vivid", swatchR: 0.86, swatchG: 0.56, swatchB: 0.24, isMonochrome: false, previewSaturation: 1.26, previewContrast: 1.18, previewBrightness: 0.0, tintR: 0.88, tintG: 0.54, tintB: 0.22, tintOpacity: 0.16),
    ]

    static func lut(by id: String) -> FilmLUTPreset? {
        allLUTs.first { $0.id == id }
    }

    static func lutID(for tonePreset: MasterTonePreset) -> String? {
        switch tonePreset {
        case .natural: return nil
        case .adamsNoir: return "adams_noir"
        case .fanHoNoir: return "fan_ho_noir"
        case .silverMinimal: return "silver_minimal"
        case .inkWash: return "ink_wash"
        case .japaneseAiry: return "japanese_airy"
        case .kodachrome: return "kodachrome_64"
        case .warmFilm: return "warm_oil_film"
        case .turnerGold: return "turner_gold"
        case .shinkaiSky: return "shinkai_sky"
        case .coastalVivid: return "coastal_vivid"
        case .nordicEpic: return "nordic_epic"
        case .kennaMist: return "kenna_mist"
        case .cinematicTealOrange: return "teal_orange_cinema"
        case .morandiMuted: return "morandi_muted"
        case .wesPastel: return "wes_pastel"
        }
    }
}
