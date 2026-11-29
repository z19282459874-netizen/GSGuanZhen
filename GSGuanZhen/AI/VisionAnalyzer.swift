import CoreVideo
import Foundation
import ImageIO
import Vision

/// 基于 Apple Vision 框架的端侧实时视觉分析器
/// 单帧并发执行：人脸检测 + 人体检测 + 视觉显著性检测 + 地平线检测 + 万物语义分类
final class VisionAnalyzer {
    private var frameCounter: Int = 0
    private var cachedClassifications: [(identifier: String, confidence: Float)] = []

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> VisionFrameResult {
        frameCounter += 1
        let shouldClassify = (frameCounter == 1) || (frameCounter % 2 == 0)

        let faceRequest = VNDetectFaceRectanglesRequest()
        let humanRequest = VNDetectHumanRectanglesRequest()
        humanRequest.upperBodyOnly = false
        let saliencyRequest = VNGenerateAttentionBasedSaliencyImageRequest()
        let horizonRequest = VNDetectHorizonRequest()

        var requests: [VNRequest] = [faceRequest, humanRequest, saliencyRequest, horizonRequest]
        let classifyRequest = VNClassifyImageRequest()
        if shouldClassify {
            requests.append(classifyRequest)
        }

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform(requests)
        } catch {
            return VisionFrameResult(
                faceRects: [],
                humanRects: [],
                salientRects: [],
                visionHorizonDegrees: nil,
                classifications: cachedClassifications
            )
        }

        let faceRects = (faceRequest.results ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        let humanRects = (humanRequest.results ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        let salientRects = (saliencyRequest.results?.first?.salientObjects ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        var horizonDegrees: Double?
        if let horizonObs = horizonRequest.results?.first, horizonObs.confidence > 0.35 {
            horizonDegrees = Double(horizonObs.angle) * 180.0 / .pi
        }

        if shouldClassify, let observations = classifyRequest.results {
            cachedClassifications = observations
                .filter { $0.confidence >= 0.18 }
                .prefix(16)
                .map { ($0.identifier, $0.confidence) }
        }

        return VisionFrameResult(
            faceRects: faceRects,
            humanRects: humanRects,
            salientRects: salientRects,
            visionHorizonDegrees: horizonDegrees,
            classifications: cachedClassifications
        )
    }

    /// Vision 坐标系原点在左下角，转换为 SwiftUI/UIKit 左上角原点的归一化坐标
    private static func visionToUIKitRect(_ rect: CGRect) -> CGRect {
        let clampedX = max(0, min(1, rect.origin.x))
        let clampedY = max(0, min(1, 1.0 - rect.origin.y - rect.size.height))
        let clampedW = max(0, min(1 - clampedX, rect.size.width))
        let clampedH = max(0, min(1 - clampedY, rect.size.height))
        return CGRect(x: clampedX, y: clampedY, width: clampedW, height: clampedH)
    }

    private static func area(_ rect: CGRect) -> CGFloat {
        rect.width * rect.height
    }
}
