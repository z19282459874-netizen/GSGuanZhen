import Foundation

/// 画面中实时识别出的语义元素（150+ 摄影词汇覆盖自然、气象、建筑、光影、美食、萌宠、静物等）
struct SemanticTag: Equatable, Identifiable, Hashable {
    let id: String
    let title: String
    let symbolName: String
    let group: SemanticGroup
    let confidence: Float
}

enum SemanticGroup: String, Equatable, Hashable {
    case mountain   // 山川峰峦
    case water      // 江河湖海瀑布
    case sky        // 天空霞光星月
    case cloudFog   // 云海薄雾雨雪
    case earth      // 大地林海花木
    case urban      // 建筑城市桥梁街景
    case light      // 霓虹夜景光影
    case food       // 美食咖啡甜品
    case animal     // 萌宠飞鸟生灵
    case portrait   // 人物人像
    case object     // 精致静物车船
}

/// 将 Apple Vision `VNClassifyImageRequest` 原始英文标签映射为精细中文摄影语义，并做多帧平滑防闪烁
final class SemanticClassifier {
    private struct Rule {
        let keywords: [String]
        let id: String
        let title: String
        let symbol: String
        let group: SemanticGroup
        let minConfidence: Float
    }

    private let rules: [Rule] = [
        // 气象与云雾（提高阈值防室内白墙/白纸误触发）
        Rule(keywords: ["fog", "mist", "haze", "smog", "vapor"], id: "fog", title: "云雾", symbol: "cloud.fog.fill", group: .cloudFog, minConfidence: 0.34),
        Rule(keywords: ["cloud", "cumulus", "overcast", "stratocumulus"], id: "cloud", title: "云海", symbol: "cloud.fill", group: .cloudFog, minConfidence: 0.36),
        Rule(keywords: ["sunset", "sunrise", "dusk", "twilight", "afterglow", "dawn"], id: "sunset", title: "霞光", symbol: "sun.horizon.fill", group: .sky, minConfidence: 0.38),
        Rule(keywords: ["rainbow"], id: "rainbow", title: "彩虹", symbol: "rainbow", group: .cloudFog, minConfidence: 0.32),
        Rule(keywords: ["snow", "glacier", "ice", "frost", "winter", "blizzard"], id: "snow", title: "雪景", symbol: "snowflake", group: .cloudFog, minConfidence: 0.32),
        Rule(keywords: ["rain", "storm", "lightning", "thunderstorm", "puddle"], id: "rain", title: "雨景", symbol: "cloud.rain.fill", group: .cloudFog, minConfidence: 0.34),

        // 夜景星月光影
        Rule(keywords: ["neon", "firework", "lantern", "chandelier", "spotlight", "bokeh"], id: "neon", title: "霓虹光影", symbol: "sparkles", group: .light, minConfidence: 0.28),
        Rule(keywords: ["night_sky", "star", "milky_way", "aurora", "constellation"], id: "starry", title: "星空", symbol: "sparkles", group: .sky, minConfidence: 0.34),
        Rule(keywords: ["moon", "lunar"], id: "moon", title: "明月", symbol: "moon.stars.fill", group: .sky, minConfidence: 0.34),
        Rule(keywords: ["night", "nighttime", "evening"], id: "night", title: "夜色", symbol: "moon.fill", group: .light, minConfidence: 0.34),
        Rule(keywords: ["silhouette", "shadow", "sunbeam", "sunlight", "sunshine"], id: "sunbeam", title: "光影", symbol: "sun.max.fill", group: .light, minConfidence: 0.32),
        Rule(keywords: ["blue_sky", "sky", "atmosphere"], id: "sky", title: "晴空", symbol: "sun.max.fill", group: .sky, minConfidence: 0.44),

        // 山川地形
        Rule(keywords: ["mountain", "peak", "volcano", "alps", "ridge", "summit", "highland", "mesa"], id: "mountain", title: "山峦", symbol: "mountain.2.fill", group: .mountain, minConfidence: 0.18),
        Rule(keywords: ["cliff", "canyon", "valley", "gorge", "ravine", "bluff"], id: "canyon", title: "峡谷崖壁", symbol: "triangle.fill", group: .mountain, minConfidence: 0.20),
        Rule(keywords: ["rock", "boulder", "stone", "cave", "hill", "slope"], id: "rock", title: "山石", symbol: "mountain.2.fill", group: .mountain, minConfidence: 0.24),

        // 江河湖海
        Rule(keywords: ["waterfall", "cascade", "rapids"], id: "waterfall", title: "瀑布", symbol: "drop.fill", group: .water, minConfidence: 0.20),
        Rule(keywords: ["ocean", "sea", "wave", "surf", "seascape"], id: "sea", title: "海浪", symbol: "water.waves", group: .water, minConfidence: 0.18),
        Rule(keywords: ["beach", "coast", "shore", "seashore", "bay", "harbor", "pier", "dock"], id: "coast", title: "海岸", symbol: "water.waves", group: .water, minConfidence: 0.20),
        Rule(keywords: ["lake", "pond", "reservoir", "lagoon", "marsh", "wetland"], id: "lake", title: "湖泊", symbol: "water.waves", group: .water, minConfidence: 0.20),
        Rule(keywords: ["river", "stream", "creek", "canal", "waterway", "fountain", "pool", "water"], id: "water", title: "水面", symbol: "water.waves", group: .water, minConfidence: 0.22),

        // 大地草木花林
        Rule(keywords: ["cherry_blossom", "sakura", "plum_blossom"], id: "sakura", title: "繁花枝头", symbol: "camera.macro", group: .earth, minConfidence: 0.20),
        Rule(keywords: ["flower", "blossom", "petal", "rose", "sunflower", "tulip", "lotus", "lily", "orchid", "bouquet", "daisy"], id: "flower", title: "花卉", symbol: "camera.macro", group: .earth, minConfidence: 0.18),
        Rule(keywords: ["autumn", "maple", "fall_foliage"], id: "autumn", title: "秋叶", symbol: "leaf.fill", group: .earth, minConfidence: 0.20),
        Rule(keywords: ["forest", "woodland", "jungle", "woods", "pine", "bamboo", "grove", "rainforest"], id: "forest", title: "林海", symbol: "tree.fill", group: .earth, minConfidence: 0.20),
        Rule(keywords: ["tree", "branch", "foliage", "leaf", "leaves", "palm", "bonsai", "cactus", "succulent", "plant"], id: "plant", title: "绿植草木", symbol: "leaf.fill", group: .earth, minConfidence: 0.24),
        Rule(keywords: ["grass", "meadow", "pasture", "lawn", "field", "prairie", "farmland", "vineyard", "wheat", "garden", "park"], id: "meadow", title: "原野大地", symbol: "globe.asia.australia.fill", group: .earth, minConfidence: 0.22),
        Rule(keywords: ["desert", "dune", "sand"], id: "desert", title: "沙丘", symbol: "sun.dust.fill", group: .earth, minConfidence: 0.22),
        Rule(keywords: ["road", "highway", "path", "trail", "sidewalk", "stair", "staircase", "escalator", "corridor", "hallway", "tunnel"], id: "leading", title: "纵深通道", symbol: "road.lanes", group: .urban, minConfidence: 0.22),

        // 建筑与城市人文
        Rule(keywords: ["bridge", "viaduct", "overpass", "arch", "archway"], id: "bridge", title: "桥梁拱门", symbol: "road.lanes.curved.right", group: .urban, minConfidence: 0.20),
        Rule(keywords: ["temple", "pagoda", "shrine", "palace", "castle", "church", "cathedral", "mosque", "monument", "pavilion"], id: "landmark", title: "古建地标", symbol: "building.columns.fill", group: .urban, minConfidence: 0.20),
        Rule(keywords: ["skyscraper", "skyline", "cityscape", "tower", "downtown", "metropolis", "city", "urban"], id: "city", title: "城市天际", symbol: "building.2.fill", group: .urban, minConfidence: 0.22),
        Rule(keywords: ["street", "alley", "plaza", "square", "crosswalk", "market", "storefront", "shop"], id: "street", title: "街头人文", symbol: "signpost.right.fill", group: .urban, minConfidence: 0.22),
        Rule(keywords: ["window", "doorway", "door", "balcony", "courtyard", "frame"], id: "window", title: "门窗画框", symbol: "rectangle.inset.filled", group: .urban, minConfidence: 0.22),
        Rule(keywords: ["building", "architecture", "house", "facade", "roof", "pillar", "column", "glass_building"], id: "architecture", title: "建筑几何", symbol: "building.fill", group: .urban, minConfidence: 0.24),
        Rule(keywords: ["cafe", "coffee_shop", "restaurant", "library", "museum", "gallery", "interior", "room", "studio"], id: "interior", title: "室内空间", symbol: "lamp.table.fill", group: .urban, minConfidence: 0.24),

        // 美食咖啡饮品
        Rule(keywords: ["coffee", "espresso", "latte", "cappuccino", "tea", "matcha", "beverage", "drink", "cocktail", "wine", "beer", "cup", "mug"], id: "drink", title: "咖啡饮品", symbol: "cup.and.saucer.fill", group: .food, minConfidence: 0.20),
        Rule(keywords: ["dessert", "cake", "pastry", "ice_cream", "chocolate", "cookie", "bakery", "croissant", "macaron", "donut"], id: "dessert", title: "烘焙甜品", symbol: "birthday.cake.fill", group: .food, minConfidence: 0.20),
        Rule(keywords: ["food", "dish", "meal", "cuisine", "noodle", "ramen", "sushi", "pizza", "burger", "salad", "fruit", "bread", "steak", "seafood", "brunch", "bowl", "plate"], id: "food", title: "美食料理", symbol: "fork.knife", group: .food, minConfidence: 0.22),

        // 动物萌宠
        Rule(keywords: ["cat", "kitten", "feline", "tabby"], id: "cat", title: "猫咪", symbol: "pawprint.fill", group: .animal, minConfidence: 0.20),
        Rule(keywords: ["dog", "puppy", "canine", "retriever", "corgi", "husky"], id: "dog", title: "狗狗", symbol: "pawprint.fill", group: .animal, minConfidence: 0.20),
        Rule(keywords: ["bird", "eagle", "seagull", "duck", "swan", "pigeon", "owl", "flamingo"], id: "bird", title: "飞鸟", symbol: "bird.fill", group: .animal, minConfidence: 0.20),
        Rule(keywords: ["butterfly", "dragonfly", "bee", "insect", "deer", "horse", "rabbit", "fish", "animal", "wildlife"], id: "animal", title: "生灵", symbol: "pawprint.fill", group: .animal, minConfidence: 0.24),

        // 交通工具 & 精致静物
        Rule(keywords: ["train", "subway", "tram", "railway", "airplane", "aircraft"], id: "transit", title: "轨交飞影", symbol: "tram.fill", group: .object, minConfidence: 0.22),
        Rule(keywords: ["car", "vehicle", "automobile", "motorcycle", "bicycle", "vespa", "boat", "ship", "sailboat", "yacht"], id: "vehicle", title: "车船光影", symbol: "car.fill", group: .object, minConfidence: 0.24),
        // 室内桌面、文具、数码与精致静物
        Rule(keywords: ["notebook", "paper", "document", "text", "handwriting", "pen", "pencil", "stationery", "page", "letter", "receipt", "notepad", "binder", "journal", "diary"], id: "deskStationery", title: "桌面静物", symbol: "doc.text.fill", group: .object, minConfidence: 0.20),
        Rule(keywords: ["camera", "lens", "watch", "perfume", "jewelry", "glasses", "book", "magazine", "vinyl", "guitar", "piano", "laptop", "keyboard", "mouse", "monitor", "screen", "display", "computer", "desk", "table", "office", "workspace", "electronics", "gadget", "headphones", "speaker", "tablet", "phone"], id: "aestheticObject", title: "质感静物", symbol: "sparkles.rectangle.stack", group: .object, minConfidence: 0.20)
    ]

    private var smoothedScores: [String: Float] = [:]
    private var tagCatalog: [String: SemanticTag] = [:]
    /// v9.0 3 帧滑动窗口时序投票池（杜绝单帧瞬态误判与标签闪烁）
    private var voteWindow: [Set<String>] = []

    func reset() {
        smoothedScores.removeAll()
        tagCatalog.removeAll()
        voteWindow.removeAll()
    }

    func update(
        rawObservations: [(identifier: String, confidence: Float)],
        hasPerson: Bool,
        hasDetectedAnimal: Bool,
        lighting: LightingDiagnosis,
        yoloObjects: [DetectedObject] = [],
        segmentation: SemanticSegmentationSummary = .empty
    ) -> [SemanticTag] {
        var frameHits: [String: SemanticTag] = [:]

        if hasPerson {
            frameHits["person"] = SemanticTag(
                id: "person",
                title: "人物",
                symbolName: "person.fill",
                group: .portrait,
                confidence: 0.92
            )
        }
        if hasDetectedAnimal {
            frameHits["pet_detected"] = SemanticTag(
                id: "pet_detected",
                title: "萌宠",
                symbolName: "pawprint.fill",
                group: .animal,
                confidence: 0.90
            )
        }
        if lighting.isBacklit {
            frameHits["backlight"] = SemanticTag(
                id: "backlight",
                title: "逆光氛围",
                symbolName: "sun.max.fill",
                group: .light,
                confidence: 0.72
            )
        }

        // 融合 YOLO11m 高置信度物体至摄影语义（弥补 VNClassifyImageRequest 低频与漏检）
        for obj in yoloObjects where obj.confidence >= 0.48 && !obj.isBackgroundFurniture {
            let lbl = obj.label
            if lbl == "cat" {
                frameHits.removeValue(forKey: "pet_detected")
                frameHits["cat"] = SemanticTag(id: "cat", title: "猫咪", symbolName: "pawprint.fill", group: .animal, confidence: obj.confidence)
            } else if lbl == "dog" {
                frameHits.removeValue(forKey: "pet_detected")
                frameHits["dog"] = SemanticTag(id: "dog", title: "狗狗", symbolName: "pawprint.fill", group: .animal, confidence: obj.confidence)
            } else if lbl == "bird" {
                frameHits.removeValue(forKey: "pet_detected")
                frameHits["bird"] = SemanticTag(id: "bird", title: "飞鸟", symbolName: "bird.fill", group: .animal, confidence: obj.confidence)
            } else if ["cup", "wine glass", "bottle"].contains(lbl) {
                frameHits["drink"] = SemanticTag(id: "drink", title: "咖啡饮品", symbolName: "cup.and.saucer.fill", group: .food, confidence: obj.confidence * 0.9)
            } else if ["cake", "donut"].contains(lbl) {
                frameHits["dessert"] = SemanticTag(id: "dessert", title: "烘焙甜品", symbolName: "birthday.cake.fill", group: .food, confidence: obj.confidence * 0.92)
            } else if ["pizza", "sandwich", "bowl", "apple", "orange", "banana", "hot dog"].contains(lbl) {
                frameHits["food"] = SemanticTag(id: "food", title: "美食料理", symbolName: "fork.knife", group: .food, confidence: obj.confidence * 0.9)
            } else if ["potted plant", "vase"].contains(lbl) {
                frameHits["plant"] = SemanticTag(id: "plant", title: "绿植草木", symbolName: "leaf.fill", group: .earth, confidence: obj.confidence * 0.85)
            } else if ["train", "airplane"].contains(lbl) {
                frameHits["transit"] = SemanticTag(id: "transit", title: "轨交飞影", symbolName: "tram.fill", group: .object, confidence: obj.confidence * 0.9)
            } else if ["car", "motorcycle", "bicycle", "boat", "bus"].contains(lbl) {
                frameHits["vehicle"] = SemanticTag(id: "vehicle", title: "车船光影", symbolName: "car.fill", group: .object, confidence: obj.confidence * 0.88)
            } else if ["book", "laptop", "clock", "cell phone", "keyboard", "mouse"].contains(lbl) {
                frameHits["aestheticObject"] = SemanticTag(id: "aestheticObject", title: "质感静物", symbolName: "sparkles.rectangle.stack", group: .object, confidence: obj.confidence * 0.88)
            }
        }

        // 强室内/桌面证据检测（禁止在室内桌面场景误报晴空/霞光/山海）
        let hasYOLOIndoorEvidence = yoloObjects.contains {
            $0.confidence >= 0.50 && CoreMLDetector.indoorEvidenceClasses.contains($0.label)
        }
        let indoorKeywords = [
            "indoor", "room", "interior", "desk", "office", "table", "furniture",
            "document", "paper", "notebook", "text", "handwriting", "pen", "pencil",
            "keyboard", "computer", "laptop", "monitor", "screen", "electronics",
            "bedroom", "living_room", "kitchen", "classroom", "library", "wall", "ceiling"
        ]
        let hasVisionIndoorEvidence = rawObservations.contains { obs in
            obs.confidence >= 0.24 && indoorKeywords.contains(where: { obs.identifier.lowercased().contains($0) })
        }
        let isStrongIndoorScene = hasYOLOIndoorEvidence || hasVisionIndoorEvidence

        // 仅采信真实植被分割比例（不再把 DeepLab VOC class 0 背景误当晴空！）
        if !isStrongIndoorScene && segmentation.vegetationRatio >= 0.28 && frameHits["plant"] == nil {
            frameHits["plant"] = SemanticTag(id: "plant", title: "绿植草木", symbolName: "leaf.fill", group: .earth, confidence: Float(min(0.82, segmentation.vegetationRatio + 0.25)))
        }

        for obs in rawObservations {
            let lower = obs.identifier.lowercased()
            for rule in rules {
                guard obs.confidence >= rule.minConfidence else { continue }
                // 室内/桌面互斥门控：压制白纸/屏幕/墙面引发的户外天空/霞光/山海幻觉
                if isStrongIndoorScene && (rule.group == .sky || rule.group == .cloudFog || rule.group == .mountain || rule.group == .water) {
                    guard obs.confidence >= 0.76 else { continue }
                }
                if rule.keywords.contains(where: { lower.contains($0) }) {
                    // 若已有精准猫/狗，移除泛化的 pet_detected
                    if rule.id == "cat" || rule.id == "dog" {
                        frameHits.removeValue(forKey: "pet_detected")
                    }
                    if let existing = frameHits[rule.id] {
                        if obs.confidence > existing.confidence {
                            frameHits[rule.id] = SemanticTag(
                                id: rule.id,
                                title: rule.title,
                                symbolName: rule.symbol,
                                group: rule.group,
                                confidence: obs.confidence
                            )
                        }
                    } else {
                        frameHits[rule.id] = SemanticTag(
                            id: rule.id,
                            title: rule.title,
                            symbolName: rule.symbol,
                            group: rule.group,
                            confidence: obs.confidence
                        )
                    }
                    break
                }
            }
        }

        let decay: Float = 0.64
        let boost: Float = 0.50

        for key in Array(smoothedScores.keys) {
            let prev = smoothedScores[key] ?? 0
            if let hit = frameHits[key] {
                smoothedScores[key] = prev * (1 - boost) + hit.confidence * boost
                tagCatalog[key] = hit
            } else {
                let next = prev * decay
                if next < 0.11 {
                    smoothedScores.removeValue(forKey: key)
                    tagCatalog.removeValue(forKey: key)
                } else {
                    smoothedScores[key] = next
                }
            }
        }

        for (key, hit) in frameHits where smoothedScores[key] == nil {
            smoothedScores[key] = hit.confidence * boost
            tagCatalog[key] = hit
        }

        // v9.0 时序投票防抖：记录最近 3 帧命中集合，要求至少 2/3 帧共识（或置信度 >= 0.80 强主类）才输出
        voteWindow.append(Set(frameHits.keys))
        if voteWindow.count > 3 {
            voteWindow.removeFirst(voteWindow.count - 3)
        }
        let requireConsensus = voteWindow.count >= 2

        let sorted = smoothedScores
            .filter { key, score in
                guard score >= 0.16 else { return false }
                if !requireConsensus || score >= 0.78 { return true }
                let votes = voteWindow.reduce(0) { $0 + ($1.contains(key) ? 1 : 0) }
                return votes >= 2
            }
            .sorted { $0.value > $1.value }
            .prefix(3)
            .compactMap { key, score -> SemanticTag? in
                guard let base = tagCatalog[key] else { return nil }
                return SemanticTag(
                    id: base.id,
                    title: base.title,
                    symbolName: base.symbolName,
                    group: base.group,
                    confidence: score
                )
            }

        return Array(sorted)
    }

    /// 结合画面语义元素与现代构图流派生成高阶摄影师级贴士
    static func directorTip(
        for tags: [SemanticTag],
        rule: CompositionRule,
        gaze: GazeDirection,
        isTopDown: Bool,
        lighting: LightingDiagnosis
    ) -> String? {
        if let alert = lighting.lightingAlert {
            return alert
        }
        if let edge = lighting.clutterEdges.first {
            return "\(edge.rawValue)边缘有杂物干扰，略微移镜或切 2x 避开"
        }

        let ids = Set(tags.map(\.id))
        let groups = Set(tags.map(\.group))

        if rule == .negativeSpace && gaze != .none {
            let side = gaze == .left ? "左侧" : "右侧"
            return "电影感视线留白：已为人物\(side)预留呼吸负空间"
        }
        if rule == .frameInFrame {
            return "画中画框式构图：将主体稳稳套入几何外框内"
        }
        if ids.contains("mountain") && (ids.contains("fog") || ids.contains("cloud")) {
            return "山峦云海：压低山脊至下 1/3，留出大片云雾留白"
        }
        if ids.contains("sunset") && groups.contains(.water) {
            return "水天霞光：中线对称拍倒影，或 2.35:1 电影宽幅出大片"
        }
        if ids.contains("leading") || ids.contains("bridge") {
            return "纵深引导线：让道路或桥面线条自然汇聚向黄金焦点"
        }
        if groups.contains(.water) && (ids.contains("lake") || ids.contains("water")) {
            return "镜面水景：打开对称构图，保持绝对水平拍出大片倒影"
        }
        if ids.contains("flower") || ids.contains("sakura") {
            return "花卉微距：用黄金螺旋聚焦花芯，切 2x 虚化杂乱背景"
        }
        if groups.contains(.animal) {
            return "萌宠抓拍：放低机位与它平视，眼睛落在螺旋焦点上"
        }
        if groups.contains(.food) {
            return isTopDown ? "美食俯拍：对齐中央十字，餐具沿对角线排布更高级" : "美食氛围：45° 黄金螺旋斜拍，保留桌角留白"
        }
        if groups.contains(.urban) {
            return "建筑极简：保持纵线横平竖直，善用极简天空负空间"
        }
        if ids.contains("neon") || ids.contains("night") {
            return "夜色光影：稳住机身，适当点按亮部压暗暗部质感"
        }
        return nil
    }
}
