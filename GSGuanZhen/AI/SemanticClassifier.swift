import Foundation

/// 画面中实时识别出的语义元素（山、水、天、地、云、雾、花、城、宠、食等）
struct SemanticTag: Equatable, Identifiable, Hashable {
    let id: String
    let title: String
    let symbolName: String
    let group: SemanticGroup
    let confidence: Float
}

enum SemanticGroup: String, Equatable, Hashable {
    case mountain   // 山川地形
    case water      // 江河湖海
    case sky        // 天空日月星辰
    case cloudFog   // 云雾气象
    case earth      // 大地草木花林
    case urban      // 建筑城市桥梁
    case food       // 美食饮品
    case animal     // 宠物飞鸟动物
    case portrait   // 人像人物
    case object     // 其他静物
}

/// 将 Apple Vision `VNClassifyImageRequest` 的原始英文标签映射为中文摄影语义，并做多帧平滑防闪烁
final class SemanticClassifier {
    private struct Rule {
        let keywords: [String]
        let id: String
        let title: String
        let symbol: String
        let group: SemanticGroup
        let minConfidence: Float
    }

    // 覆盖山、水、天、地、云、雾、霞、雪、林、花、城、桥、宠、食等核心摄影元素
    private let rules: [Rule] = [
        // 云雾气象（优先于泛化的天空）
        Rule(keywords: ["fog", "mist", "haze", "smog"], id: "fog", title: "云雾", symbol: "cloud.fog.fill", group: .cloudFog, minConfidence: 0.22),
        Rule(keywords: ["cloud", "cumulus", "overcast"], id: "cloud", title: "云朵", symbol: "cloud.fill", group: .cloudFog, minConfidence: 0.24),
        Rule(keywords: ["sunset", "sunrise", "dusk", "twilight", "afterglow"], id: "sunset", title: "霞光", symbol: "sun.horizon.fill", group: .sky, minConfidence: 0.22),
        Rule(keywords: ["rainbow"], id: "rainbow", title: "彩虹", symbol: "rainbow", group: .cloudFog, minConfidence: 0.25),
        Rule(keywords: ["snow", "glacier", "ice", "frost", "winter"], id: "snow", title: "雪景", symbol: "snowflake", group: .cloudFog, minConfidence: 0.24),
        Rule(keywords: ["rain", "storm", "lightning"], id: "rain", title: "雨景", symbol: "cloud.rain.fill", group: .cloudFog, minConfidence: 0.25),

        // 天空星月
        Rule(keywords: ["night_sky", "star", "milky_way", "aurora"], id: "starry", title: "星空", symbol: "sparkles", group: .sky, minConfidence: 0.22),
        Rule(keywords: ["moon"], id: "moon", title: "明月", symbol: "moon.stars.fill", group: .sky, minConfidence: 0.25),
        Rule(keywords: ["blue_sky", "sky", "atmosphere"], id: "sky", title: "天空", symbol: "sun.max.fill", group: .sky, minConfidence: 0.26),

        // 山川地形
        Rule(keywords: ["mountain", "peak", "volcano", "alps", "ridge", "summit"], id: "mountain", title: "山峦", symbol: "mountain.2.fill", group: .mountain, minConfidence: 0.22),
        Rule(keywords: ["cliff", "canyon", "valley", "gorge", "rock", "boulder", "hill"], id: "cliff", title: "山谷岩壁", symbol: "triangle.fill", group: .mountain, minConfidence: 0.24),

        // 水系
        Rule(keywords: ["waterfall", "cascade"], id: "waterfall", title: "瀑布", symbol: "drop.fill", group: .water, minConfidence: 0.24),
        Rule(keywords: ["ocean", "sea", "wave", "surf", "coast", "shore", "beach", "seashore"], id: "sea", title: "海面", symbol: "water.waves", group: .water, minConfidence: 0.22),
        Rule(keywords: ["lake", "pond", "reservoir", "lagoon"], id: "lake", title: "湖泊", symbol: "water.waves", group: .water, minConfidence: 0.22),
        Rule(keywords: ["river", "stream", "creek", "canal", "waterway", "water"], id: "water", title: "水面", symbol: "water.waves", group: .water, minConfidence: 0.25),

        // 大地与草木花林
        Rule(keywords: ["forest", "woodland", "jungle", "woods", "pine", "bamboo"], id: "forest", title: "林海", symbol: "tree.fill", group: .earth, minConfidence: 0.24),
        Rule(keywords: ["tree", "branch", "foliage", "leaf", "leaves", "autumn"], id: "tree", title: "草木", symbol: "leaf.fill", group: .earth, minConfidence: 0.26),
        Rule(keywords: ["flower", "blossom", "petal", "rose", "sunflower", "tulip", "cherry_blossom", "bouquet"], id: "flower", title: "花卉", symbol: "camera.macro", group: .earth, minConfidence: 0.22),
        Rule(keywords: ["grass", "meadow", "pasture", "lawn", "field", "prairie", "farmland"], id: "meadow", title: "原野大地", symbol: "globe.asia.australia.fill", group: .earth, minConfidence: 0.24),
        Rule(keywords: ["desert", "dune", "sand"], id: "desert", title: "沙地", symbol: "sun.dust.fill", group: .earth, minConfidence: 0.24),
        Rule(keywords: ["road", "highway", "path", "trail", "sidewalk", "ground", "soil", "land"], id: "ground", title: "大地道路", symbol: "road.lanes", group: .earth, minConfidence: 0.26),

        // 建筑与城市
        Rule(keywords: ["bridge", "viaduct", "overpass"], id: "bridge", title: "桥梁", symbol: "road.lanes.curved.right", group: .urban, minConfidence: 0.24),
        Rule(keywords: ["temple", "pagoda", "shrine", "palace", "castle", "church", "cathedral", "tower"], id: "landmark", title: "古建地标", symbol: "building.columns.fill", group: .urban, minConfidence: 0.24),
        Rule(keywords: ["skyscraper", "skyline", "cityscape", "city", "downtown", "urban"], id: "city", title: "城市", symbol: "building.2.fill", group: .urban, minConfidence: 0.24),
        Rule(keywords: ["street", "alley", "plaza", "crosswalk"], id: "street", title: "街景", symbol: "signpost.right.fill", group: .urban, minConfidence: 0.25),
        Rule(keywords: ["building", "architecture", "house", "facade", "roof"], id: "architecture", title: "建筑", symbol: "building.fill", group: .urban, minConfidence: 0.26),
        Rule(keywords: ["interior", "room", "bedroom", "living_room", "cafe", "office", "window"], id: "interior", title: "室内空间", symbol: "lamp.table.fill", group: .urban, minConfidence: 0.26),

        // 美食饮品
        Rule(keywords: ["coffee", "espresso", "latte", "tea", "beverage", "drink", "cocktail", "wine"], id: "drink", title: "饮品", symbol: "cup.and.saucer.fill", group: .food, minConfidence: 0.24),
        Rule(keywords: ["dessert", "cake", "pastry", "ice_cream", "chocolate", "cookie"], id: "dessert", title: "甜品", symbol: "birthday.cake.fill", group: .food, minConfidence: 0.24),
        Rule(keywords: ["food", "dish", "meal", "cuisine", "noodle", "ramen", "sushi", "pizza", "burger", "salad", "fruit", "bread", "meat", "seafood"], id: "food", title: "美食", symbol: "fork.knife", group: .food, minConfidence: 0.24),

        // 动物萌宠
        Rule(keywords: ["cat", "kitten", "feline"], id: "cat", title: "猫咪", symbol: "pawprint.fill", group: .animal, minConfidence: 0.24),
        Rule(keywords: ["dog", "puppy", "canine"], id: "dog", title: "狗狗", symbol: "pawprint.fill", group: .animal, minConfidence: 0.24),
        Rule(keywords: ["bird", "eagle", "seagull", "duck", "swan", "pigeon"], id: "bird", title: "飞鸟", symbol: "bird.fill", group: .animal, minConfidence: 0.24),
        Rule(keywords: ["animal", "wildlife", "horse", "deer", "butterfly"], id: "animal", title: "生灵", symbol: "pawprint.fill", group: .animal, minConfidence: 0.26),

        // 交通工具 & 科技静物
        Rule(keywords: ["car", "vehicle", "automobile", "motorcycle", "bicycle", "train", "airplane", "boat", "ship"], id: "vehicle", title: "车船光影", symbol: "car.fill", group: .object, minConfidence: 0.26),
        Rule(keywords: ["computer", "laptop", "keyboard", "phone", "camera", "watch", "book"], id: "desk", title: "桌面静物", symbol: "desktopcomputer", group: .object, minConfidence: 0.26)
    ]

    // 时间平滑分数表（指数衰减，避免单个元素闪烁跳变）
    private var smoothedScores: [String: Float] = [:]
    private var tagCatalog: [String: SemanticTag] = [:]

    func reset() {
        smoothedScores.removeAll()
        tagCatalog.removeAll()
    }

    /// 输入 Vision 原始 (identifier, confidence) 列表，返回最多 3 个稳定且高置信度的中文语义标签
    func update(rawObservations: [(identifier: String, confidence: Float)], hasPerson: Bool) -> [SemanticTag] {
        var frameHits: [String: SemanticTag] = [:]

        if hasPerson {
            let personTag = SemanticTag(
                id: "person",
                title: "人物",
                symbolName: "person.fill",
                group: .portrait,
                confidence: 0.92
            )
            frameHits[personTag.id] = personTag
        }

        for obs in rawObservations {
            let lower = obs.identifier.lowercased()
            for rule in rules {
                guard obs.confidence >= rule.minConfidence else { continue }
                if rule.keywords.contains(where: { lower.contains($0) }) {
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

        // 所有已缓存标签先做时间衰减，本帧命中的标签做 EMA 拉升
        let decay: Float = 0.62
        let boost: Float = 0.48

        for key in Array(smoothedScores.keys) {
            let prev = smoothedScores[key] ?? 0
            if let hit = frameHits[key] {
                smoothedScores[key] = prev * (1 - boost) + hit.confidence * boost
                tagCatalog[key] = hit
            } else {
                let next = prev * decay
                if next < 0.12 {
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

        // 取出分数最高、且不重复的最多 3 个语义元素
        let sorted = smoothedScores
            .filter { $0.value >= 0.18 }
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

    /// 根据当前识别到的元素组合，生成专属的摄影构图贴士
    static func contextualTip(for tags: [SemanticTag], isTopDown: Bool) -> String? {
        let ids = Set(tags.map(\.id))
        let groups = Set(tags.map(\.group))

        if ids.contains("mountain") && (ids.contains("fog") || ids.contains("cloud")) {
            return "山峦云雾：建议山占下 1/3，留出 2/3 云海呼吸感"
        }
        if ids.contains("sunset") && groups.contains(.water) {
            return "水天霞光：可取中线拍倒影对称，或下 1/3 突出晚霞"
        }
        if ids.contains("sunset") || ids.contains("rainbow") {
            return "绝美天色：建议压低地平线至下 1/3，多留天空"
        }
        if groups.contains(.water) && groups.contains(.sky) {
            return "水天相接：保持地平线完全水平，取三分或对称构图"
        }
        if ids.contains("mountain") {
            return "山川构图：将山峰顶点落在三分交点附近更有张力"
        }
        if ids.contains("fog") {
            return "云雾意境：适当留白，突出近景与远景层次感"
        }
        if ids.contains("waterfall") {
            return "瀑布竖构图：让水流沿竖向三分线倾泻而下"
        }
        if ids.contains("forest") || ids.contains("ground") {
            return "纵深景致：利用树干或道路作为向心引导线"
        }
        if ids.contains("flower") {
            return "花卉特写：主体放三分点，避开杂乱边缘"
        }
        if ids.contains("cat") || ids.contains("dog") {
            return "萌宠抓拍：放低手机至宠物视线高度更生动"
        }
        if groups.contains(.food) {
            return isTopDown ? "美食俯拍：对齐中央十字，餐具居中更高级" : "美食构图：45° 斜拍或 90° 垂直俯拍更出片"
        }
        if groups.contains(.urban) {
            return "建筑线条：保持机身横平竖直，避免边缘歪斜"
        }
        if ids.contains("starry") || ids.contains("moon") {
            return "夜空构图：保持机身稳定，留出暗部前景衬托"
        }
        return nil
    }
}
