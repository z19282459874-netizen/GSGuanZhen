import CoreImage
import CoreVideo
import Foundation
import QuartzCore
import UIKit
import Vision

/// AI 优选连拍候选帧评分结果
struct BurstScoredCandidate {
    let image: UIImage
    let totalScore: Int
    let sharpnessScore: Double
    let faceEyeScore: Double
    let compositionScore: Int
}

/// AI 优选连拍引擎（5 张 / 8 张极速连拍 + 端侧智能评片）：
/// 综合三大指标自动挑出最佳成片：
/// 1. 清晰度/防手抖评分（边缘梯度能量）
/// 2. 人像睁眼与五官清晰度（VNDetectFaceLandmarksRequest）
/// 3. 实时 AI 构图得分与曝光平衡度
final class BurstSelectorEngine {
    private let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])
    private let lock = NSLock()

    private var isCapturing: Bool = false
    private var targetCount: Int = 5
    private var lastSampleTime: CFTimeInterval = 0
    private let minInterval: CFTimeInterval = 0.13
    private var mirrorHorizontally: Bool = false

    private var candidates: [(image: UIImage, compScore: Int)] = []
    private var onProgress: ((Int, Int) -> Void)?
    private var onComplete: ((BurstScoredCandidate?, [UIImage]) -> Void)?

    var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isCapturing
    }

    func start(
        count: BurstShotCount,
        mirrorHorizontally: Bool,
        onProgress: @escaping (Int, Int) -> Void,
        onComplete: @escaping (BurstScoredCandidate?, [UIImage]) -> Void
    ) {
        lock.lock()
        self.targetCount = count.rawValue
        self.mirrorHorizontally = mirrorHorizontally
        self.lastSampleTime = 0
        self.candidates.removeAll(keepingCapacity: true)
        self.onProgress = onProgress
        self.onComplete = onComplete
        self.isCapturing = true
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        isCapturing = false
        candidates.removeAll()
        onProgress = nil
        onComplete = nil
        lock.unlock()
    }

    func processFrame(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        liveCompositionScore: Int
    ) {
        lock.lock()
        guard isCapturing else {
            lock.unlock()
            return
        }
        let now = CACurrentMediaTime()
        guard now - lastSampleTime >= minInterval else {
            lock.unlock()
            return
        }
        lastSampleTime = now
        let target = targetCount
        let mirrored = mirrorHorizontally
        let progressCb = onProgress
        let completeCb = onComplete
        lock.unlock()

        var frameCI = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let origin = frameCI.extent.origin
        if origin.x != 0 || origin.y != 0 {
            frameCI = frameCI.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
        }
        if mirrored {
            let w = frameCI.extent.width
            frameCI = frameCI.transformed(by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -w, y: 0))
        }

        guard let cg = ciContext.createCGImage(frameCI, from: frameCI.extent) else { return }
        let uiImage = UIImage(cgImage: cg, scale: 1.0, orientation: .up)

        lock.lock()
        candidates.append((image: uiImage, compScore: liveCompositionScore))
        let collected = candidates.count
        let finished = collected >= target
        let snapshot = finished ? candidates : []
        if finished {
            isCapturing = false
            candidates.removeAll()
            onProgress = nil
            onComplete = nil
        }
        lock.unlock()

        if let progressCb {
            DispatchQueue.main.async {
                progressCb(collected, target)
            }
        }

        if finished {
            DispatchQueue.global(qos: .userInitiated).async {
                let scored = snapshot.map { item in
                    Self.evaluate(image: item.image, compScore: item.compScore)
                }
                let best = scored.max(by: { $0.totalScore < $1.totalScore })
                let allImages = snapshot.map(\.image)
                if let completeCb {
                    DispatchQueue.main.async {
                        completeCb(best, allImages)
                    }
                }
            }
        }
    }

    private static func evaluate(image: UIImage, compScore: Int) -> BurstScoredCandidate {
        guard let cg = image.cgImage else {
            return BurstScoredCandidate(image: image, totalScore: compScore, sharpnessScore: 0.5, faceEyeScore: 0.5, compositionScore: compScore)
        }

        // 1. 清晰度评分（降采样边缘拉普拉斯梯度方差）
        let sharpness = computeSharpnessScore(cgImage: cg)

        // 2. 人像眼部睁开与表情置信度评分
        let faceEye = computeFaceEyeScore(cgImage: cg)

        // 综合评分（清晰度 45% + 构图分 35% + 眼神/五官 20%）
        let compNorm = Double(max(0, min(100, compScore))) / 100.0
        let total = Int(round((sharpness * 0.45 + compNorm * 0.35 + faceEye * 0.20) * 100.0))

        return BurstScoredCandidate(
            image: image,
            totalScore: max(55, min(99, total)),
            sharpnessScore: sharpness,
            faceEyeScore: faceEye,
            compositionScore: compScore
        )
    }

    private static func computeSharpnessScore(cgImage: CGImage) -> Double {
        let w = 96
        let h = 128
        var pixels = [UInt8](repeating: 0, count: w * h)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(
            data: &pixels,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return 0.65
        }
        ctx.interpolationQuality = .medium
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))

        var energy: Double = 0
        var count = 0
        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let c = Double(pixels[y * w + x])
                let lap = abs(
                    4.0 * c
                    - Double(pixels[(y - 1) * w + x])
                    - Double(pixels[(y + 1) * w + x])
                    - Double(pixels[y * w + (x - 1)])
                    - Double(pixels[y * w + (x + 1)])
                )
                energy += lap
                count += 1
            }
        }
        let meanLap = count > 0 ? (energy / Double(count)) : 12.0
        return max(0.15, min(1.0, meanLap / 36.0))
    }

    private static func computeFaceEyeScore(cgImage: CGImage) -> Double {
        let req = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([req])
            guard let faces = req.results, !faces.isEmpty else {
                // 非人像场景给予中性高分，不影响静物/风光评选
                return 0.80
            }
            var bestScore = 0.55
            for face in faces {
                let quality = Double(face.confidence)
                var eyeOpenBonus = 0.25
                if let left = face.landmarks?.leftEye?.normalizedPoints,
                   let right = face.landmarks?.rightEye?.normalizedPoints,
                   left.count >= 4, right.count >= 4 {
                    let leftH = (left.map(\.y).max() ?? 0) - (left.map(\.y).min() ?? 0)
                    let leftW = max(0.001, (left.map(\.x).max() ?? 0) - (left.map(\.x).min() ?? 0))
                    let rightH = (right.map(\.y).max() ?? 0) - (right.map(\.y).min() ?? 0)
                    let rightW = max(0.001, (right.map(\.x).max() ?? 0) - (right.map(\.x).min() ?? 0))
                    let ear = ((leftH / leftW) + (rightH / rightW)) * 0.5
                    // 正常睁眼纵横比 > 0.24；闭眼 < 0.14
                    eyeOpenBonus = max(0.0, min(0.45, (ear - 0.12) * 2.2))
                }
                bestScore = max(bestScore, min(1.0, quality * 0.55 + eyeOpenBonus))
            }
            return bestScore
        } catch {
            return 0.75
        }
    }
}
