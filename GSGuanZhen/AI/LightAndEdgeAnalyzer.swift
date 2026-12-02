import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import ImageIO
import UIKit

/// 端侧极速像素级光影、32 通道实时直方图、对焦峰值（Focus Peaking）与过曝斑马纹（Zebra）分析器
final class LightAndEdgeAnalyzer {
    private let cols = 24
    private let rows = 32
    private lazy var ciContext = CIContext(options: [.useSoftwareRenderer: false])

    func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        primarySubjectRect: CGRect?,
        secondaryObjectRects: [CGRect]
    ) -> LightingDiagnosis {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return .neutral
        }

        let bufW = CVPixelBufferGetWidth(pixelBuffer)
        let bufH = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard bufW > 16, bufH > 16 else { return .neutral }

        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        var grid = [Double](repeating: 0, count: cols * rows)
        var bins = [Double](repeating: 0, count: 32)

        var totalLuma = 0.0
        var overCount = 0
        var underCount = 0
        var centerSum = 0.0
        var centerCount = 0
        var outerSum = 0.0
        var outerCount = 0

        let isFrontMirrored = (orientation == .leftMirrored)

        for r in 0..<rows {
            let sy = (Double(r) + 0.5) / Double(rows)
            for c in 0..<cols {
                let sx = (Double(c) + 0.5) / Double(cols)

                let px: Int
                let py: Int
                if isFrontMirrored {
                    px = max(0, min(bufW - 1, Int(sy * Double(bufW - 1))))
                    py = max(0, min(bufH - 1, Int(sx * Double(bufH - 1))))
                } else {
                    px = max(0, min(bufW - 1, Int(sy * Double(bufW - 1))))
                    py = max(0, min(bufH - 1, Int((1.0 - sx) * Double(bufH - 1))))
                }

                let offset = py * bytesPerRow + px * 4
                let b = Double(ptr[offset])
                let g = Double(ptr[offset + 1])
                let red = Double(ptr[offset + 2])
                let luma = (0.299 * red + 0.587 * g + 0.114 * b) / 255.0

                grid[r * cols + c] = luma
                totalLuma += luma
                let binIdx = max(0, min(31, Int(luma * 31.99)))
                bins[binIdx] += 1.0

                if luma > 0.96 { overCount += 1 }
                if luma < 0.06 { underCount += 1 }

                let inCenter = (sx >= 0.25 && sx <= 0.75 && sy >= 0.25 && sy <= 0.75)
                if inCenter {
                    centerSum += luma
                    centerCount += 1
                } else {
                    outerSum += luma
                    outerCount += 1
                }
            }
        }

        // 归一化 32 通道直方图 + 轻微 3 点平滑
        let maxBin = max(1.0, bins.max() ?? 1.0)
        var normBins = bins.map { min(1.0, $0 / maxBin) }
        if normBins.count == 32 {
            var smoothed = normBins
            for i in 1..<31 {
                smoothed[i] = normBins[i - 1] * 0.2 + normBins[i] * 0.6 + normBins[i + 1] * 0.2
            }
            normBins = smoothed
        }

        let totalSamples = Double(cols * rows)
        let avgLuma = totalLuma / totalSamples
        let overRatio = Double(overCount) / totalSamples
        let underRatio = Double(underCount) / totalSamples
        let centerLuma = centerCount > 0 ? centerSum / Double(centerCount) : avgLuma
        let outerLuma = outerCount > 0 ? outerSum / Double(outerCount) : avgLuma

        let isBacklit = (outerLuma - centerLuma) > 0.22 && outerLuma > 0.58 && centerLuma < 0.45

        var bgSum = 0.0
        var bgSqSum = 0.0
        var bgCount = 0.0
        for r in 0..<rows {
            let sy = (Double(r) + 0.5) / Double(rows)
            for c in 0..<cols {
                let sx = (Double(c) + 0.5) / Double(cols)
                if let subj = primarySubjectRect, subj.contains(CGPoint(x: sx, y: sy)) {
                    continue
                }
                let v = grid[r * cols + c]
                bgSum += v
                bgSqSum += v * v
                bgCount += 1.0
            }
        }
        let bgVariance: Double
        if bgCount > 10 {
            let mean = bgSum / bgCount
            bgVariance = max(0, bgSqSum / bgCount - mean * mean)
        } else {
            bgVariance = 0.08
        }
        let bgStd = sqrt(bgVariance)
        let cleanliness = max(0.0, min(1.0, 1.0 - (bgStd - 0.07) / 0.21))

        var clutterSet = Set<ClutterEdge>()
        for obj in secondaryObjectRects {
            if let primary = primarySubjectRect, primary.intersects(obj) {
                continue
            }
            let area = obj.width * obj.height
            guard area >= 0.015 && area <= 0.22 else { continue }
            if obj.minX < 0.03 { clutterSet.insert(.left) }
            if obj.maxX > 0.97 { clutterSet.insert(.right) }
            if obj.minY < 0.03 { clutterSet.insert(.top) }
            if obj.maxY > 0.97 { clutterSet.insert(.bottom) }
        }

        let leftEdgeGrad = edgeGradient(grid: grid, col: 0)
        let rightEdgeGrad = edgeGradient(grid: grid, col: cols - 1)
        let subjectTouchesLeft = (primarySubjectRect?.minX ?? 1.0) < 0.12
        let subjectTouchesRight = (primarySubjectRect?.maxX ?? 0.0) > 0.88

        if leftEdgeGrad > 0.145 && !subjectTouchesLeft && cleanliness > 0.35 {
            clutterSet.insert(.left)
        }
        if rightEdgeGrad > 0.145 && !subjectTouchesRight && cleanliness > 0.35 {
            clutterSet.insert(.right)
        }

        let orderedClutter: [ClutterEdge] = [.left, .right, .top, .bottom].filter { clutterSet.contains($0) }

        let loc = LocalizationManager.shared
        let lightingAlert: String?
        if overRatio > 0.14 {
            lightingAlert = loc.t("高光过曝预警：下调 EV 或点按亮部保留细节", en: "Highlight clip: lower EV or tap bright area", ja: "白飛び警告：EVを下げるか明部をタップ")
        } else if isBacklit {
            lightingAlert = loc.t("逆光氛围：点按亮部拍剪影，或点按主体补亮", en: "Backlit: tap highlights for silhouette or subject", ja: "逆光：明部でシルエット、被写体で明るく")
        } else if avgLuma < 0.14 || underRatio > 0.55 {
            lightingAlert = loc.t("暗光环境：稳住机身防手抖，优先借用环境光", en: "Low light: hold steady for crisp detail", ja: "暗所：手ブレに注意して安定させてください")
        } else {
            lightingAlert = nil
        }

        return LightingDiagnosis(
            averageLuma: avgLuma,
            overexposedRatio: overRatio,
            underexposedRatio: underRatio,
            isBacklit: isBacklit,
            backgroundCleanliness: cleanliness,
            clutterEdges: orderedClutter,
            lightingAlert: lightingAlert,
            histogramBins: normBins
        )
    }

    /// 生成 PRO 模式「实时对焦峰值（冰蓝锐利边缘描边）」与「高光过曝斑马纹」轻量遮罩图（< 1.5ms）
    func renderProAssistOverlay(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        focusPeaking: Bool,
        zebraStripes: Bool
    ) -> UIImage? {
        guard focusPeaking || zebraStripes else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }

        let bufW = CVPixelBufferGetWidth(pixelBuffer)
        let bufH = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard bufW > 32, bufH > 32 else { return nil }

        let outW = 144
        let outH = 192
        var rgba = [UInt8](repeating: 0, count: outW * outH * 4)
        var lumaBuf = [Int](repeating: 0, count: outW * outH)
        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        let isFrontMirrored = (orientation == .leftMirrored)

        for y in 0..<outH {
            let sy = Double(y) / Double(outH - 1)
            for x in 0..<outW {
                let sx = Double(x) / Double(outW - 1)
                let px: Int
                let py: Int
                if isFrontMirrored {
                    px = max(0, min(bufW - 1, Int(sy * Double(bufW - 1))))
                    py = max(0, min(bufH - 1, Int(sx * Double(bufH - 1))))
                } else {
                    px = max(0, min(bufW - 1, Int(sy * Double(bufW - 1))))
                    py = max(0, min(bufH - 1, Int((1.0 - sx) * Double(bufH - 1))))
                }
                let src = py * bytesPerRow + px * 4
                let luma = (77 * Int(ptr[src + 2]) + 150 * Int(ptr[src + 1]) + 29 * Int(ptr[src])) >> 8
                lumaBuf[y * outW + x] = luma

                // 高光过曝斑马纹（亮度 >= 242 且 45° 斜条纹）
                if zebraStripes && luma >= 242 && ((x + y) % 6 < 3) {
                    let dst = (y * outW + x) * 4
                    rgba[dst] = 255
                    rgba[dst + 1] = 105
                    rgba[dst + 2] = 105
                    rgba[dst + 3] = 205
                }
            }
        }

        // 冰川浅蓝高反差边缘对焦峰值（Sobel 梯度）
        if focusPeaking {
            for y in 1..<(outH - 1) {
                for x in 1..<(outW - 1) {
                    let gx = abs(lumaBuf[y * outW + (x + 1)] - lumaBuf[y * outW + (x - 1)])
                    let gy = abs(lumaBuf[(y + 1) * outW + x] - lumaBuf[(y - 1) * outW + x])
                    let mag = gx + gy
                    if mag > 58 {
                        let dst = (y * outW + x) * 4
                        let alpha = UInt8(min(235, (mag - 50) * 3))
                        rgba[dst] = 78
                        rgba[dst + 1] = 212
                        rgba[dst + 2] = 255
                        rgba[dst + 3] = alpha
                    }
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let cgImage = CGImage(
                width: outW,
                height: outH,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: outW * 4,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    private func edgeGradient(grid: [Double], col: Int) -> Double {
        let startRow = rows / 5
        let endRow = rows - rows / 5
        var sum = 0.0
        var count = 0.0
        for r in startRow..<(endRow - 1) {
            let a = grid[r * cols + col]
            let b = grid[(r + 1) * cols + col]
            sum += abs(a - b)
            count += 1.0
        }
        return count > 0 ? sum / count : 0
    }
}
