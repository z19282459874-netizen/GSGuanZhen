import CoreGraphics
import CoreML
import CoreVideo
import Foundation
import ImageIO
import UIKit
import Vision

/// 离线千类场景与美学氛围诊断结果（由 EfficientNet-V2-M FP16 驱动）
struct AestheticSceneDiagnosis: Equatable {
    let atmosphereTitle: String
    let recommendedLUTID: String
    let aestheticScore: Int      // 0–100 综合光影/语义美学分
    let topConfidence: Float

    static let empty = AestheticSceneDiagnosis(
        atmosphereTitle: "",
        recommendedLUTID: "fuji_classic_chrome",
        aestheticScore: 0,
        topConfidence: 0
    )
}

/// GS Frame v5.0 离线千类美学与场景氛围大模型（EfficientNet-V2-M FP16，~102 MB）：
/// - 后台 `.utility` 异步懒加载，零阻塞冷启动与 60fps 取景
/// - 实时取景低频运行或暗房按需分析，输出摄影氛围标签、智能推荐电影 LUT 与美学共鸣分
final class AestheticSceneAnalyzer {
    static let shared = AestheticSceneAnalyzer()

    private let modelLock = NSLock()
    private var visionModel: VNCoreMLModel?
    private var _isLoaded: Bool = false

    var isLoaded: Bool {
        modelLock.lock()
        defer { modelLock.unlock() }
        return _isLoaded
    }

    private init() {
        preloadAsync()
    }

    private func locateModelURL() -> URL? {
        Bundle.main.url(forResource: "AestheticSceneNet", withExtension: "mlmodelc", subdirectory: "Models")
            ?? Bundle.main.url(forResource: "AestheticSceneNet", withExtension: "mlmodelc")
    }

    func preloadAsync() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            self.modelLock.lock()
            let already = self.visionModel != nil
            self.modelLock.unlock()
            if already { return }

            guard let url = self.locateModelURL() else { return }
            do {
                let config = MLModelConfiguration()
                config.computeUnits = .all
                let mlModel = try MLModel(contentsOf: url, configuration: config)
                let vnModel = try VNCoreMLModel(for: mlModel)
                self.modelLock.lock()
                self.visionModel = vnModel
                self._isLoaded = true
                self.modelLock.unlock()
            } catch {
                self.modelLock.lock()
                self._isLoaded = false
                self.modelLock.unlock()
            }
        }
    }

    /// 离线分析静态照片的场景氛围与推荐电影 LUT（用于 AI 暗房智能配片）
    func analyze(image: UIImage) -> AestheticSceneDiagnosis {
        modelLock.lock()
        let activeModel = visionModel
        modelLock.unlock()
        guard let activeModel else {
            preloadAsync()
            return .empty
        }
        guard let cg = MasterToneProcessor.normalizeOrientation(image).cgImage else { return .empty }

        let request = VNCoreMLRequest(model: activeModel)
        request.imageCropAndScaleOption = .centerCrop
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
        guard (try? handler.perform([request])) != nil,
              let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let probs = obs.featureValue.multiArrayValue else {
            return .empty
        }
        return decodeSceneProbs(probs)
    }

    /// 低频后台分析取景帧（由 VisionAnalyzer 错峰调用，零阻塞）
    func analyze(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> AestheticSceneDiagnosis {
        modelLock.lock()
        let activeModel = visionModel
        modelLock.unlock()
        guard let activeModel else { return .empty }

        let request = VNCoreMLRequest(model: activeModel)
        request.imageCropAndScaleOption = .centerCrop
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation, options: [:])
        guard (try? handler.perform([request])) != nil,
              let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let probs = obs.featureValue.multiArrayValue else {
            return .empty
        }
        return decodeSceneProbs(probs)
    }

    /// 解析 1000 类 ImageNet 概率分布并映射至专业摄影氛围与电影 LUT
    private func decodeSceneProbs(_ array: MLMultiArray) -> AestheticSceneDiagnosis {
        let count = min(1000, array.count)
        guard count == 1000 else { return .empty }

        var topIdx = 0
        var topProb: Float = 0
        var entropy: Float = 0

        if array.dataType == .float32 {
            let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: count)
            for i in 0..<count {
                let p = ptr[i]
                if p > topProb {
                    topProb = p
                    topIdx = i
                }
                if p > 1e-5 {
                    entropy -= p * log(p)
                }
            }
        } else {
            for i in 0..<count {
                let p = array[i].floatValue
                if p > topProb {
                    topProb = p
                    topIdx = i
                }
                if p > 1e-5 {
                    entropy -= p * log(p)
                }
            }
        }

        // 基于语义聚焦度（低熵 + 高置信度）计算离线视觉主体纯度/美学共鸣分
        let focusClarity = max(0.0, min(1.0, 1.0 - (entropy / 5.2)))
        let score = Int(round(62.0 + focusClarity * 24.0 + min(1.0, topProb * 1.4) * 14.0))

        let (title, lutID) = mapImageNetClassToPhotographyAtmosphere(classIndex: topIdx)
        return AestheticSceneDiagnosis(
            atmosphereTitle: title,
            recommendedLUTID: lutID,
            aestheticScore: max(58, min(99, score)),
            topConfidence: topProb
        )
    }

    private func mapImageNetClassToPhotographyAtmosphere(classIndex idx: Int) -> (String, String) {
        let loc = LocalizationManager.shared
        switch idx {
        // 自然山川 / 海岸 / 湖泊 / 晚霞 (970...980)
        case 970, 972, 979, 980:
            return (loc.t("史诗山川风光", en: "Alpine Epic", ja: "雄大な山岳"), "nordic_epic")
        case 971, 973, 975, 976, 977, 978:
            return (loc.t("海岸晴空风光", en: "Coastal Horizon", ja: "海岸・海景"), "coastal_vivid")
        // 美食 / 咖啡 / 静物餐桌 (923...969)
        case 923...969:
            return (loc.t("温暖食色静物", en: "Culinary Warmth", ja: "グルメ・静物"), "kodak_portra_400")
        // 花卉 / 植物 / 森林微距 (985...998)
        case 985...998:
            return (loc.t("清新森系花卉", en: "Botanical Airy", ja: "ボタニカル"), "fuji_pro_400h")
        // 建筑 / 教堂 / 桥梁 / 古迹 (449, 460, 483, 497, 500, 536, 538, 663, 668, 698, 725, 832, 839)
        case 449, 460, 483, 497, 500, 536, 538, 663, 668, 698, 725, 832, 839:
            return (loc.t("建筑几何光影", en: "Architectural Geometry", ja: "建築ジオメトリ"), "leica_chrome")
        // 街拍车辆 / 霓虹交通 / 城市夜色 (407, 436, 468, 511, 609, 627, 656, 717, 751, 817, 829, 920)
        case 407, 436, 468, 511, 609, 627, 656, 717, 751, 817, 829, 920:
            return (loc.t("电影街头夜色", en: "Cinematic Street", ja: "シネマ街角"), "cinestill_800t")
        // 动物 / 宠物 / 野生生灵 (0...397)
        case 0...397:
            return (loc.t("灵动生态纪实", en: "Wildlife & Pet", ja: "生き物・ペット"), "kodak_ektar_100")
        // 人文服饰 / 人像氛围 (452, 515, 610, 614, 655, 797, 834, 841, 869)
        case 452, 515, 610, 614, 655, 797, 834, 841, 869:
            return (loc.t("胶片人像氛围", en: "Editorial Portrait", ja: "ポートレート"), "kodak_portra_800")
        default:
            return (loc.t("大师纪实光影", en: "Documentary Light", ja: "ドキュメンタリー"), "fuji_classic_chrome")
        }
    }
}
