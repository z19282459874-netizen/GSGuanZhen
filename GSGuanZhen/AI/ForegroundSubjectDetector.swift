import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import ImageIO
import Vision

/// 端侧任意前景主体引擎（突破 COCO 80 类限制）：
/// - iOS 17+：调用 Apple Neural Engine 原生 `VNGenerateForegroundInstanceMaskRequest`（iPhone 照片长按抠图同款引擎）
///   直接读取 `instanceMask` 计算每个前景实例的「精确边界框 + 像素级视觉质心」，支持花卉、美食、建筑细节、手表、雕塑等万物！
/// - iOS 16：优雅降级至可见画幅内的 `VNGenerateAttentionBasedSaliencyImageRequest`。
final class ForegroundSubjectDetector {
    private lazy var ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])
    private var workBuffer: CVPixelBuffer?
    private var workWidth: Int = 0
    private var workHeight: Int = 0

    /// 在屏幕可见画幅内提取任意前景主体（返回屏幕可见归一化坐标 [0, 1]×[0, 1]）
    func detect(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect,
        semanticFallbackLabel: String
    ) -> [ForegroundSubject] {
        guard let cropped = renderVisibleCrop(
            from: pixelBuffer,
            orientation: orientation,
            visibleSensorRect: visibleSensorRect
        ) else {
            return []
        }

        if #available(iOS 17.0, *) {
            let instances = detectWithInstanceMask(
                croppedBuffer: cropped,
                fallbackLabel: semanticFallbackLabel
            )
            if !instances.isEmpty {
                return instances
            }
        }

        return detectWithAttentionSaliency(
            croppedBuffer: cropped,
            fallbackLabel: semanticFallbackLabel
        )
    }

    @available(iOS 17.0, *)
    private func detectWithInstanceMask(
        croppedBuffer: CVPixelBuffer,
        fallbackLabel: String
    ) -> [ForegroundSubject] {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: croppedBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let obs = request.results?.first else { return [] }
        let instanceIndices = obs.allInstances
        guard !instanceIndices.isEmpty else { return [] }

        let maskBuffer = obs.instanceMask
        CVPixelBufferLockBaseAddress(maskBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(maskBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(maskBuffer) else { return [] }
        let maskW = CVPixelBufferGetWidth(maskBuffer)
        let maskH = CVPixelBufferGetHeight(maskBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(maskBuffer)
        guard maskW > 8, maskH > 8 else { return [] }

        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        let stepX = max(1, maskW / 64)
        let stepY = max(1, maskH / 64)

        struct Accum {
            var count: Int = 0
            var sumX: Double = 0
            var sumY: Double = 0
            var minX: Int = Int.max
            var maxX: Int = 0
            var minY: Int = Int.max
            var maxY: Int = 0
        }

        var stats: [Int: Accum] = [:]
        var sampledTotal = 0

        var y = 0
        while y < maskH {
            let rowPtr = ptr.advanced(by: y * bytesPerRow)
            var x = 0
            while x < maskW {
                sampledTotal += 1
                let idx = Int(rowPtr[x])
                if idx > 0 {
                    var acc = stats[idx] ?? Accum()
                    acc.count += 1
                    acc.sumX += Double(x)
                    acc.sumY += Double(y)
                    if x < acc.minX { acc.minX = x }
                    if x > acc.maxX { acc.maxX = x }
                    if y < acc.minY { acc.minY = y }
                    if y > acc.maxY { acc.maxY = y }
                    stats[idx] = acc
                }
                x += stepX
            }
            y += stepY
        }

        guard sampledTotal > 0 else { return [] }
        let invW = 1.0 / Double(max(1, maskW - 1))
        let invH = 1.0 / Double(max(1, maskH - 1))

        var subjects: [ForegroundSubject] = []
        for (_, acc) in stats {
            let coverage = Double(acc.count) / Double(sampledTotal)
            // 排除极小噪点 (< 1.2%) 与占满几乎全屏的背景误分割 (> 78%)
            guard coverage >= 0.012 && coverage <= 0.78 else { continue }

            let bx = max(0, min(1, Double(acc.minX) * invW))
            let by = max(0, min(1, Double(acc.minY) * invH))
            let bMaxX = max(bx, min(1, Double(acc.maxX) * invW))
            let bMaxY = max(by, min(1, Double(acc.maxY) * invH))
            let bw = bMaxX - bx
            let bh = bMaxY - by
            guard bw >= 0.045, bh >= 0.045 else { continue }

            let cx = max(0, min(1, (acc.sumX / Double(acc.count)) * invW))
            let cy = max(0, min(1, (acc.sumY / Double(acc.count)) * invH))

            subjects.append(
                ForegroundSubject(
                    boundingBox: CGRect(x: bx, y: by, width: bw, height: bh),
                    maskCentroid: CGPoint(x: cx, y: cy),
                    coverageRatio: CGFloat(coverage),
                    label: fallbackLabel
                )
            )
        }

        // 按画面中心亲和度 × 合理覆盖面积排序
        return subjects.sorted { lhs, rhs in
            let dl = hypot(lhs.maskCentroid.x - 0.5, lhs.maskCentroid.y - 0.5)
            let dr = hypot(rhs.maskCentroid.x - 0.5, rhs.maskCentroid.y - 0.5)
            let sl = Double(lhs.coverageRatio) * max(0.25, 1.0 - Double(dl) * 1.1)
            let sr = Double(rhs.coverageRatio) * max(0.25, 1.0 - Double(dr) * 1.1)
            return sl > sr
        }
    }

    private func detectWithAttentionSaliency(
        croppedBuffer: CVPixelBuffer,
        fallbackLabel: String
    ) -> [ForegroundSubject] {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: croppedBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let obs = request.results?.first, let objects = obs.salientObjects else { return [] }
        return objects.compactMap { obj in
            let r = obj.boundingBox
            let x = max(0, min(1, r.origin.x))
            let y = max(0, min(1, 1.0 - r.origin.y - r.size.height))
            let w = max(0, min(1 - x, r.size.width))
            let h = max(0, min(1 - y, r.size.height))
            let area = w * h
            guard area >= 0.025 && area <= 0.72 else { return nil }
            let box = CGRect(x: x, y: y, width: w, height: h)
            return ForegroundSubject(
                boundingBox: box,
                maskCentroid: CGPoint(x: box.midX, y: box.midY),
                coverageRatio: area,
                label: fallbackLabel
            )
        }
    }

    /// 将原始相机帧按 visibleSensorRect 裁切并等比缩放至长边 320px，供前景抠图超高速推理
    private func renderVisibleCrop(
        from pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visibleSensorRect: CGRect
    ) -> CVPixelBuffer? {
        let oriented = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let fullExtent = oriented.extent
        guard fullExtent.width > 16, fullExtent.height > 16 else { return nil }

        let visX = max(0, min(0.95, visibleSensorRect.minX))
        let visY = max(0, min(0.95, visibleSensorRect.minY))
        let visW = max(0.05, min(1.0 - visX, visibleSensorRect.width))
        let visH = max(0.05, min(1.0 - visY, visibleSensorRect.height))

        let ciCropX = fullExtent.minX + visX * fullExtent.width
        let ciCropY = fullExtent.minY + (1.0 - visY - visH) * fullExtent.height
        let ciCropW = visW * fullExtent.width
        let ciCropH = visH * fullExtent.height
        let cropRect = CGRect(x: ciCropX, y: ciCropY, width: ciCropW, height: ciCropH).integral
        guard cropRect.width > 8, cropRect.height > 8 else { return nil }

        let maxLongEdge: CGFloat = 320.0
        let scale = min(1.0, maxLongEdge / max(cropRect.width, cropRect.height))
        let dstW = max(32, (Int((cropRect.width * scale).rounded()) / 2) * 2)
        let dstH = max(32, (Int((cropRect.height * scale).rounded()) / 2) * 2)

        guard let target = ensureWorkBuffer(width: dstW, height: dstH) else { return nil }

        let sx = CGFloat(dstW) / cropRect.width
        let sy = CGFloat(dstH) / cropRect.height
        let transformed = oriented
            .cropped(to: cropRect)
            .transformed(by: CGAffineTransform(translationX: -cropRect.minX, y: -cropRect.minY))
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))

        let dstBounds = CGRect(x: 0, y: 0, width: dstW, height: dstH)
        ciContext.render(transformed, to: target, bounds: dstBounds, colorSpace: CGColorSpaceCreateDeviceRGB())
        return target
    }

    private func ensureWorkBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        if let existing = workBuffer, workWidth == width, workHeight == height {
            return existing
        }
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        var pb: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pb
        )
        if status == kCVReturnSuccess, let pb {
            workBuffer = pb
            workWidth = width
            workHeight = height
            return pb
        }
        return nil
    }
}
