import CoreGraphics
import CoreML
import CoreVideo
import Foundation
import ImageIO
import Vision

/// 端侧 CoreML YOLO11m 80 类高精度目标检测器（FP16 + NMS，Apple Neural Engine 加速）
final class CoreMLDetector {
    private var visionModel: VNCoreMLModel?
    private(set) var isLoaded: Bool = false

    init() {
        loadModelIfAvailable()
    }

    private func loadModelIfAvailable() {
        let modelURL = Bundle.main.url(forResource: "YOLO11m", withExtension: "mlmodelc", subdirectory: "Models")
            ?? Bundle.main.url(forResource: "YOLO11m", withExtension: "mlmodelc")
        guard let modelURL else { return }

        do {
            let config = MLModelConfiguration()
            config.computeUnits = .all
            let mlModel = try MLModel(contentsOf: modelURL, configuration: config)
            self.visionModel = try VNCoreMLModel(for: mlModel)
            self.isLoaded = true
        } catch {
            self.isLoaded = false
        }
    }

    func detect(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> [DetectedObject] {
        guard let visionModel else { return [] }

        let request = VNCoreMLRequest(model: visionModel)
        request.imageCropAndScaleOption = .scaleFill

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let observations = request.results as? [VNRecognizedObjectObservation] else {
            return []
        }

        var results: [DetectedObject] = []
        results.reserveCapacity(min(12, observations.count))

        for (index, obs) in observations.prefix(12).enumerated() {
            guard let topLabel = obs.labels.first, topLabel.confidence >= 0.32 else { continue }
            let rect = visionToUIKitRect(obs.boundingBox)
            guard rect.width >= 0.03, rect.height >= 0.03 else { continue }

            let rawLabel = topLabel.identifier.lowercased()
            let zh = Self.cocoChineseMap[rawLabel] ?? topLabel.identifier
            results.append(
                DetectedObject(
                    id: "\(rawLabel)_\(index)",
                    label: rawLabel,
                    zhLabel: zh,
                    confidence: topLabel.confidence,
                    boundingBox: rect
                )
            )
        }

        // 按画面中心亲和度 × 面积 × 置信度综合排序，把最核心主体排在首位
        return results.sorted { lhs, rhs in
            Self.salienceScore(lhs) > Self.salienceScore(rhs)
        }
    }

    private static func salienceScore(_ obj: DetectedObject) -> Double {
        let distFromCenter = hypot(Double(obj.center.x - 0.5), Double(obj.center.y - 0.5))
        let centerWeight = max(0.35, 1.0 - distFromCenter * 0.9)
        let areaWeight = min(0.55, Double(obj.area)) * 1.4 + 0.15
        let priorityBoost: Double = (obj.label == "person" || obj.label == "cat" || obj.label == "dog" || obj.label == "bird") ? 1.35 : 1.0
        return Double(obj.confidence) * centerWeight * areaWeight * priorityBoost
    }

    private func visionToUIKitRect(_ rect: CGRect) -> CGRect {
        let x = max(0, min(1, rect.origin.x))
        let y = max(0, min(1, 1.0 - rect.origin.y - rect.size.height))
        let w = max(0, min(1 - x, rect.size.width))
        let h = max(0, min(1 - y, rect.size.height))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private static let cocoChineseMap: [String: String] = [
        "person": "人物", "bicycle": "单车", "car": "汽车", "motorcycle": "机车",
        "airplane": "飞机", "bus": "巴士", "train": "列车", "truck": "卡车",
        "boat": "舟船", "traffic light": "信号灯", "bench": "长椅", "bird": "飞鸟",
        "cat": "猫咪", "dog": "狗狗", "horse": "骏马", "sheep": "绵羊",
        "cow": "牛群", "elephant": "大象", "bear": "熊", "zebra": "斑马",
        "giraffe": "长颈鹿", "backpack": "背包", "umbrella": "雨伞", "handbag": "手袋",
        "suitcase": "行李箱", "kite": "风筝", "surfboard": "冲浪板", "bottle": "瓶器",
        "wine glass": "酒杯", "cup": "杯盏", "bowl": "餐碗", "banana": "香蕉",
        "apple": "苹果", "sandwich": "三明治", "orange": "橙子", "pizza": "披萨",
        "donut": "甜点", "cake": "蛋糕", "chair": "座椅", "couch": "沙发",
        "potted plant": "绿植", "bed": "床榻", "dining table": "餐桌", "laptop": "电脑",
        "cell phone": "手机", "book": "书籍", "clock": "时钟", "vase": "花瓶",
        "teddy bear": "玩偶"
    ]
}
