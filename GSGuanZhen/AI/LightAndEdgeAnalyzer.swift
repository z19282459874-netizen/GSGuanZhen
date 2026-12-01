import CoreGraphics
import CoreVideo
import Foundation
import ImageIO

/// 端侧极速像素级光影、背景纯净度与边缘杂物穿帮分析器（单帧耗时 < 1.5ms）
final class LightAndEdgeAnalyzer {
    private let cols = 24
    private let rows = 32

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

                // 将屏幕竖屏归一化坐标 (sx, sy) 映射回原始横屏 CVPixelBuffer 像素坐标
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

        let totalSamples = Double(cols * rows)
        let avgLuma = totalLuma / totalSamples
        let overRatio = Double(overCount) / totalSamples
        let underRatio = Double(underCount) / totalSamples
        let centerLuma = centerCount > 0 ? centerSum / Double(centerCount) : avgLuma
        let outerLuma = outerCount > 0 ? outerSum / Double(outerCount) : avgLuma

        // 逆光判断：背景明显亮于主体/中心，且背景偏亮
        let isBacklit = (outerLuma - centerLuma) > 0.22 && outerLuma > 0.58 && centerLuma < 0.45

        // 计算背景纯净度（外围或非主体区域的亮度标准差越小，负空间越纯净极简）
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
        // 标准差 <= 0.09 视为极简干净背景，>= 0.28 视为杂乱
        let cleanliness = max(0.0, min(1.0, 1.0 - (bgStd - 0.07) / 0.21))

        // 边缘杂物穿帮检测：结合 Vision 边缘半截次要物体 + 左右边缘高频突变
        var clutterSet = Set<ClutterEdge>()

        // 1) 检查被画面边界半截裁断的次要显著物体（排除主主体）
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

        // 2) 检查左右边缘条带是否局部出现高反差杂物侵入（主主体不在该侧边缘时）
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

        // 生成简洁光影诊断警报
        let lightingAlert: String?
        if overRatio > 0.14 {
            lightingAlert = "高光过曝预警：点按亮部压暗曝光保留细节"
        } else if isBacklit {
            lightingAlert = "逆光氛围：点按亮部拍剪影，或点按主体补亮"
        } else if avgLuma < 0.14 || underRatio > 0.55 {
            lightingAlert = "暗光环境：稳住机身防手抖，优先借用环境光"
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
            lightingAlert: lightingAlert
        )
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
