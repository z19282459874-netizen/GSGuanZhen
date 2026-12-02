import CoreImage
import CoreImage.CIFilterBuiltins
import CoreVideo
import Foundation
import QuartzCore
import UIKit
import Vision

/// 手持流光慢门 / 长曝光计算引擎（0.5s / 1s / 2s / 4s）：
/// 无需三脚架即可在视频流中实时完成多帧配准 + GPU 增量合成：
/// - 丝绸流水（Silky Water）：渐进等权均值融合 + 手持平移对齐，流水云雾丝滑如绢
/// - 城市车轨（Light Trails）：渐进高光峰值叠加（CILightenBlendMode），车灯霓虹拉出流动光轨
/// - 夜景降噪（Night Stack）：手持防抖对齐 + 多帧均值压制暗部噪点 + 微幅阴影提亮
final class LongExposureEngine {
    private let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])
    private let lock = NSLock()

    private var isCapturing: Bool = false
    private var style: LongExposureStyle = .silkyWater
    private var duration: Double = 2.0
    private var startTime: CFTimeInterval = 0
    private var lastPreviewEmitTime: CFTimeInterval = 0
    private var frameCount: Int = 0

    private var referenceCGImage: CGImage?
    private var accumulatedCI: CIImage?
    private var canvasExtent: CGRect = .zero
    private var mirrorHorizontally: Bool = false

    private var onProgress: ((Double, UIImage?) -> Void)?
    private var onComplete: ((UIImage?) -> Void)?

    var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isCapturing
    }

    func start(
        style: LongExposureStyle,
        duration: LongExposureDuration,
        mirrorHorizontally: Bool,
        onProgress: @escaping (Double, UIImage?) -> Void,
        onComplete: @escaping (UIImage?) -> Void
    ) {
        lock.lock()
        self.style = style
        self.duration = duration.rawValue
        self.startTime = CACurrentMediaTime()
        self.lastPreviewEmitTime = 0
        self.frameCount = 0
        self.referenceCGImage = nil
        self.accumulatedCI = nil
        self.canvasExtent = .zero
        self.mirrorHorizontally = mirrorHorizontally
        self.onProgress = onProgress
        self.onComplete = onComplete
        self.isCapturing = true
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        isCapturing = false
        referenceCGImage = nil
        accumulatedCI = nil
        onProgress = nil
        onComplete = nil
        lock.unlock()
    }

    /// 供 CameraManager 视频流回调送入每一帧（已在 visionQueue 串行执行）
    func processFrame(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        lock.lock()
        guard isCapturing else {
            lock.unlock()
            return
        }
        let currentStyle = style
        let totalDuration = duration
        let startT = startTime
        let mirrored = mirrorHorizontally
        let progressCb = onProgress
        let completeCb = onComplete
        lock.unlock()

        let now = CACurrentMediaTime()
        let elapsed = now - startT
        let progress = max(0.0, min(1.0, elapsed / max(0.25, totalDuration)))

        var frameCI = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let origin = frameCI.extent.origin
        if origin.x != 0 || origin.y != 0 {
            frameCI = frameCI.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
        }
        if mirrored {
            let w = frameCI.extent.width
            frameCI = frameCI.transformed(by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -w, y: 0))
        }

        if frameCount == 0 {
            canvasExtent = frameCI.extent
            accumulatedCI = frameCI
            referenceCGImage = ciContext.createCGImage(frameCI, from: canvasExtent)
            frameCount = 1
        } else {
            var alignedFrame = frameCI

            // 丝绸流水与夜景降噪执行手持平移防抖配准（每隔一帧或低抖动下对齐，兼顾速度与清晰度）
            if currentStyle != .lightTrails, let refCG = referenceCGImage {
                if let tx = computeTranslationOffset(reference: refCG, target: frameCI) {
                    // 限制最大补偿位移防止剧烈甩机拖边
                    let maxShift = min(canvasExtent.width, canvasExtent.height) * 0.06
                    if abs(tx.tx) < maxShift && abs(tx.ty) < maxShift {
                        alignedFrame = frameCI
                            .transformed(by: tx)
                            .clampedToExtent()
                            .cropped(to: canvasExtent)
                    }
                }
            }

            if let acc = accumulatedCI {
                switch currentStyle {
                case .silkyWater, .nightStack:
                    // 增量等权均值：newAcc = acc * ((N-1)/N) + frame * (1/N)
                    let weight = CGFloat(1.0 / Double(frameCount + 1))
                    accumulatedCI = blendLinear(base: acc, overlay: alignedFrame, alpha: weight)
                case .lightTrails:
                    // 车轨流光：高光峰值叠加（保留暗部静物，光点连成丝滑光带）
                    if let lighten = CIFilter(name: "CILightenBlendMode") {
                        lighten.setValue(alignedFrame, forKey: kCIInputImageKey)
                        lighten.setValue(acc, forKey: kCIInputBackgroundImageKey)
                        accumulatedCI = lighten.outputImage?.cropped(to: canvasExtent) ?? acc
                    }
                }

                // 每 6 帧做一次中间栅格化，防止 CoreImage 滤镜图过深导致显存暴涨
                if frameCount % 6 == 0,
                   let currentAcc = accumulatedCI,
                   let bakedCG = ciContext.createCGImage(currentAcc, from: canvasExtent) {
                    accumulatedCI = CIImage(cgImage: bakedCG)
                }
            }
            frameCount += 1
        }

        // 每 ~120ms 回传一张实时流动预览图，让用户在取景器里亲眼看着画面渐变成慢门流光
        var previewImage: UIImage? = nil
        if now - lastPreviewEmitTime >= 0.12, let acc = accumulatedCI {
            lastPreviewEmitTime = now
            let previewScale = min(1.0, 960.0 / max(1.0, max(canvasExtent.width, canvasExtent.height)))
            let scaled = acc.transformed(by: CGAffineTransform(scaleX: previewScale, y: previewScale))
            if let cg = ciContext.createCGImage(scaled, from: scaled.extent) {
                previewImage = UIImage(cgImage: cg)
            }
        }

        if let progressCb {
            DispatchQueue.main.async {
                progressCb(progress, previewImage)
            }
        }

        if elapsed >= totalDuration {
            var finalCI = accumulatedCI
            if currentStyle == .nightStack, let img = finalCI {
                // 夜景堆栈微幅暗部提亮与对比度还原
                let shadow = CIFilter.highlightShadowAdjust()
                shadow.inputImage = img
                shadow.shadowAmount = 0.28
                shadow.highlightAmount = 0.92
                finalCI = shadow.outputImage?.cropped(to: canvasExtent) ?? img
            }

            var finalUIImage: UIImage? = nil
            if let img = finalCI, let cg = ciContext.createCGImage(img, from: canvasExtent) {
                finalUIImage = UIImage(cgImage: cg, scale: 1.0, orientation: .up)
            }

            cancel()
            if let completeCb {
                DispatchQueue.main.async {
                    completeCb(finalUIImage)
                }
            }
        }
    }

    private func blendLinear(base: CIImage, overlay: CIImage, alpha: CGFloat) -> CIImage {
        let matrix = CIFilter.colorMatrix()
        matrix.inputImage = overlay
        matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: alpha)
        guard let alphaOverlay = matrix.outputImage,
              let comp = CIFilter(name: "CISourceOverCompositing") else {
            return base
        }
        comp.setValue(alphaOverlay, forKey: kCIInputImageKey)
        comp.setValue(base, forKey: kCIInputBackgroundImageKey)
        return comp.outputImage?.cropped(to: canvasExtent) ?? base
    }

    private func computeTranslationOffset(reference: CGImage, target: CIImage) -> CGAffineTransform? {
        let req = VNTranslationalImageRegistrationRequest(targetedCIImage: target, options: [:])
        let handler = VNImageRequestHandler(cgImage: reference, orientation: .up, options: [:])
        do {
            try handler.perform([req])
            if let obs = req.results?.first as? VNImageTranslationAlignmentObservation {
                return obs.alignmentTransform
            }
        } catch {}
        return nil
    }
}
