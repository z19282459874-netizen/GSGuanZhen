import CoreVideo
import Foundation
import ImageIO
import Vision

/// 端侧 5 维离线视觉感知器：
/// 人脸+视线 yaw + 人体 + 萌宠精准框 + 门窗几何框 + 多物体显著性 + 地平线 + 万物分类 + 像素光影杂物诊断
final class VisionAnalyzer {
    private let lightAnalyzer = LightAndEdgeAnalyzer()

    private var frameCounter: Int = 0
    private var cachedClassifications: [(identifier: String, confidence: Float)] = []
    private var cachedFrameRects: [CGRect] = []
    private var cachedObjectRects: [CGRect] = []

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> VisionFrameResult {
        frameCounter += 1
        let runHeavy = (frameCounter == 1) || (frameCounter % 2 == 0)

        let faceRequest = VNDetectFaceRectanglesRequest()
        let humanRequest = VNDetectHumanRectanglesRequest()
        humanRequest.upperBodyOnly = false
        let animalRequest = VNRecognizeAnimalsRequest()
        let saliencyRequest = VNGenerateAttentionBasedSaliencyImageRequest()
        let horizonRequest = VNDetectHorizonRequest()

        var requests: [VNRequest] = [
            faceRequest,
            humanRequest,
            animalRequest,
            saliencyRequest,
            horizonRequest
        ]

        let classifyRequest = VNClassifyImageRequest()
        let rectRequest = VNDetectRectanglesRequest()
        rectRequest.minimumAspectRatio = 0.35
        rectRequest.maximumAspectRatio = 1.0
        rectRequest.minimumSize = 0.30
        rectRequest.minimumConfidence = 0.65
        rectRequest.maximumObservations = 2
        let objectnessRequest = VNGenerateObjectnessBasedSaliencyImageRequest()

        if runHeavy {
            requests.append(contentsOf: [classifyRequest, rectRequest, objectnessRequest])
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
                primaryFaceYaw: nil,
                humanRects: [],
                animalRects: [],
                salientRects: [],
                objectRects: cachedObjectRects,
                frameRects: cachedFrameRects,
                visionHorizonDegrees: nil,
                classifications: cachedClassifications,
                lighting: .neutral
            )
        }

        let sortedFaces = (faceRequest.results ?? [])
            .sorted { Self.area(Self.visionToUIKitRect($0.boundingBox)) > Self.area(Self.visionToUIKitRect($1.boundingBox)) }
        let faceRects = sortedFaces.map { Self.visionToUIKitRect($0.boundingBox) }
        let primaryFaceYaw = sortedFaces.first?.yaw?.doubleValue

        let humanRects = (humanRequest.results ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        let animalRects = (animalRequest.results ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        let salientRects = (saliencyRequest.results?.first?.salientObjects ?? [])
            .map { Self.visionToUIKitRect($0.boundingBox) }
            .sorted { Self.area($0) > Self.area($1) }

        var horizonDegrees: Double?
        if let horizonObs = horizonRequest.results?.first, horizonObs.confidence > 0.35 {
            horizonDegrees = Double(horizonObs.angle) * 180.0 / .pi
        }

        if runHeavy {
            if let observations = classifyRequest.results {
                cachedClassifications = observations
                    .filter { $0.confidence >= 0.16 }
                    .prefix(18)
                    .map { ($0.identifier, $0.confidence) }
            }
            if let rects = rectRequest.results {
                cachedFrameRects = rects
                    .map { Self.visionToUIKitRect($0.boundingBox) }
                    .filter {
                        let a = Self.area($0)
                        return a >= 0.14 && a <= 0.88
                    }
                    .sorted { Self.area($0) > Self.area($1) }
            }
            if let objs = objectnessRequest.results?.first?.salientObjects {
                cachedObjectRects = objs.map { Self.visionToUIKitRect($0.boundingBox) }
            }
        }

        let roughPrimarySubject = humanRects.first ?? faceRects.first ?? animalRects.first ?? salientRects.first
        let lighting = lightAnalyzer.analyze(
            pixelBuffer: pixelBuffer,
            orientation: orientation,
            primarySubjectRect: roughPrimarySubject,
            secondaryObjectRects: cachedObjectRects
        )

        return VisionFrameResult(
            faceRects: faceRects,
            primaryFaceYaw: primaryFaceYaw,
            humanRects: humanRects,
            animalRects: animalRects,
            salientRects: salientRects,
            objectRects: cachedObjectRects,
            frameRects: cachedFrameRects,
            visionHorizonDegrees: horizonDegrees,
            classifications: cachedClassifications,
            lighting: lighting
        )
    }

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
