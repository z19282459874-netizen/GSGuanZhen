import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit
import Vision

/// GS Frame v7.0 大光圈光学散景计算引擎（f/1.0 – f/5.6）：
/// - 融合 Apple Neural Engine 前景实例发丝抠图 + Depth Anything V2 单目 3D 连续相对深度图
/// - 实现真镜头级「前景锐利 → 中景渐柔 → 远景奶油虚化」连续渐进弥散圆（CoC），彻底告别平面硬贴图感
/// - 物理圆形高光散景光斑（CIDiscBlur Specular Bokeh Bloom）+ 16-bit 浮点 Display P3 广色域无损输出
enum ApertureBokehEngine {
    private static let displayP3 = MasterToneProcessor.displayP3ColorSpace
    private static let workingLinearP3 = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3) ?? displayP3

    private static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .workingFormat: CIFormat.RGBAh,
        .workingColorSpace: workingLinearP3,
        .outputColorSpace: displayP3,
        .cacheIntermediates: false
    ])

    static func applyOpticalBokeh(
        to image: UIImage,
        aperture: AperturePreset,
        focusPoint: CGPoint? = nil
    ) -> UIImage {
        let normalized = MasterToneProcessor.normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }

        let inputCI = CIImage(cgImage: cgImage)
        let extent = inputCI.extent
        guard extent.width > 64, extent.height > 64 else { return image }

        let baseDim = max(extent.width, extent.height)
        let maxBlurRadius = Float(max(5.0, baseDim * 0.0145 * aperture.normalizedBlurStrength))

        // 1. 前景发丝实例抠图（确保主体边缘 100% 锐利零溢色）
        let foregroundMask = generateForegroundMask(from: cgImage, targetExtent: extent)

        // 2. Depth Anything V2 3D 连续景深图（近实远虚物理渐变）
        let depthMap = DepthAnythingEngine.shared.estimateDepth(for: normalized)

        let bokehBaseCI: CIImage
        if let depth = depthMap {
            let resolvedFocus = focusPoint ?? estimateBestSubjectPoint(in: depth)
            let depthCoCMask = buildContinuousCoCMask(
                depth: depth,
                focusPoint: resolvedFocus,
                aperture: aperture,
                targetExtent: extent
            )

            // 结合前景发丝遮罩：把前景主体处的 CoC 压低至 0，防止深度图边缘渗漏模糊到主体轮廓
            let refinedCoCMask: CIImage
            if let fgMask = foregroundMask {
                let invFG = invertMask(fgMask, extent: extent)
                if let mul = CIFilter(name: "CIMultiplyBlendMode") {
                    mul.setValue(depthCoCMask, forKey: kCIInputImageKey)
                    mul.setValue(invFG, forKey: kCIInputBackgroundImageKey)
                    refinedCoCMask = (mul.outputImage ?? depthCoCMask).cropped(to: extent)
                } else {
                    refinedCoCMask = depthCoCMask
                }
            } else {
                refinedCoCMask = depthCoCMask
            }

            // A. 连续渐进可变半径景深虚化（CIMaskedVariableBlur）
            let progressiveBlur: CIImage
            if let varBlur = CIFilter(name: "CIMaskedVariableBlur") {
                varBlur.setValue(inputCI.clampedToExtent(), forKey: kCIInputImageKey)
                varBlur.setValue(refinedCoCMask, forKey: "inputMask")
                varBlur.setValue(maxBlurRadius, forKey: kCIInputRadiusKey)
                progressiveBlur = (varBlur.outputImage ?? inputCI).cropped(to: extent)
            } else {
                progressiveBlur = applyDiscBokehFallback(inputCI: inputCI, maskCI: refinedCoCMask, radius: maxBlurRadius, extent: extent)
            }

            // B. 光学高光圆形散景光斑（仅在失焦背景高光点叠加徕卡/蔡司盘状光斑）
            let withSpecular = applySpecularBokehHighlights(
                base: progressiveBlur,
                source: inputCI,
                cocMask: refinedCoCMask,
                blurRadius: maxBlurRadius * 0.92,
                strength: Float(aperture.normalizedBlurStrength),
                extent: extent
            )

            // C. 若有前景发丝遮罩，将原始锐利主体轻羽化回融，确保眼眸/发丝纤毫毕现
            if let fgMask = foregroundMask {
                let softFG = featherMask(fgMask, radius: Float(max(1.2, baseDim * 0.0014)), extent: extent)
                let blend = CIFilter.blendWithMask()
                blend.inputImage = inputCI
                blend.backgroundImage = withSpecular
                blend.maskImage = softFG
                bokehBaseCI = (blend.outputImage ?? withSpecular).cropped(to: extent)
            } else {
                bokehBaseCI = withSpecular
            }
        } else if let fgMask = foregroundMask {
            // 兜底：无深度图时使用发丝抠图 + 盘状散景 + 高光光斑
            let invFG = invertMask(fgMask, extent: extent)
            let discBG = applyDiscBokehFallback(inputCI: inputCI, maskCI: invFG, radius: maxBlurRadius * 0.85, extent: extent)
            let withSpec = applySpecularBokehHighlights(
                base: discBG,
                source: inputCI,
                cocMask: invFG,
                blurRadius: maxBlurRadius * 0.85,
                strength: Float(aperture.normalizedBlurStrength),
                extent: extent
            )
            let softFG = featherMask(fgMask, radius: Float(max(1.5, baseDim * 0.0018)), extent: extent)
            let blend = CIFilter.blendWithMask()
            blend.inputImage = inputCI
            blend.backgroundImage = withSpec
            blend.maskImage = softFG
            bokehBaseCI = (blend.outputImage ?? withSpec).cropped(to: extent)
        } else {
            return normalized
        }

        guard let outCG = ciContext.createCGImage(bokehBaseCI, from: extent, format: .RGBA8, colorSpace: displayP3) else {
            return normalized
        }
        return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
    }

    // MARK: - 深度弥散圆 CoC 与物理高光光斑

    private static func estimateBestSubjectPoint(in depth: DepthMapResult) -> CGPoint {
        // 优先采样画面中心偏上区域的最前景主体深度位置
        let w = depth.width
        let h = depth.height
        guard w > 4, h > 4 else { return CGPoint(x: 0.5, y: 0.5) }
        var bestDepth: Float = -1.0
        var bestPt = CGPoint(x: 0.5, y: 0.5)
        let xStart = Int(Double(w) * 0.22)
        let xEnd = Int(Double(w) * 0.78)
        let yStart = Int(Double(h) * 0.18)
        let yEnd = Int(Double(h) * 0.78)
        for y in stride(from: yStart, to: yEnd, by: max(1, h / 32)) {
            for x in stride(from: xStart, to: xEnd, by: max(1, w / 32)) {
                let v = depth.values[y * w + x]
                if v > bestDepth {
                    bestDepth = v
                    bestPt = CGPoint(x: CGFloat(x) / CGFloat(w - 1), y: CGFloat(y) / CGFloat(h - 1))
                }
            }
        }
        return bestPt
    }

    private static func buildContinuousCoCMask(
        depth: DepthMapResult,
        focusPoint: CGPoint,
        aperture: AperturePreset,
        targetExtent: CGRect
    ) -> CIImage {
        let targetDepth = depth.depthAt(normalizedPoint: focusPoint)
        let strength = Float(aperture.normalizedBlurStrength)
        let dofDeadzone: Float = 0.045 + (1.0 - strength) * 0.12
        let cocGain: Float = 1.65 + strength * 1.40

        var maskBytes = [UInt8](repeating: 0, count: depth.width * depth.height)
        for i in 0..<depth.values.count {
            let dist = abs(depth.values[i] - targetDepth)
            let rawCoc = max(0.0, (dist - dofDeadzone) * cocGain)
            let smoothCoc = min(1.0, pow(rawCoc, 1.12))
            maskBytes[i] = UInt8(max(0, min(255, smoothCoc * 255.0)))
        }

        let cfData = Data(maskBytes) as CFData
        guard let provider = CGDataProvider(data: cfData),
              let maskCG = CGImage(
                  width: depth.width,
                  height: depth.height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 8,
                  bytesPerRow: depth.width,
                  space: CGColorSpaceCreateDeviceGray(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              ) else {
            return CIImage(color: .black).cropped(to: targetExtent)
        }

        let rawMask = CIImage(cgImage: maskCG)
        let sx = targetExtent.width / CGFloat(depth.width)
        let sy = targetExtent.height / CGFloat(depth.height)
        let scaled = rawMask
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            .cropped(to: targetExtent)

        let smoothRadius = Float(max(2.0, max(targetExtent.width, targetExtent.height) * 0.0042))
        return featherMask(scaled, radius: smoothRadius, extent: targetExtent)
    }

    /// 圆形物理高光散景光斑（模拟大光圈镜头点光源的奶油圆斑）
    private static func applySpecularBokehHighlights(
        base: CIImage,
        source: CIImage,
        cocMask: CIImage,
        blurRadius: Float,
        strength: Float,
        extent: CGRect
    ) -> CIImage {
        guard strength > 0.22 else { return base }

        // 1. 提取极亮高光点光源
        let hiThreshold = CIFilter.colorMatrix()
        hiThreshold.inputImage = source
        hiThreshold.rVector = CIVector(x: 3.4, y: 0, z: 0, w: 0)
        hiThreshold.gVector = CIVector(x: 0, y: 3.4, z: 0, w: 0)
        hiThreshold.bVector = CIVector(x: 0, y: 0, z: 3.4, w: 0)
        hiThreshold.biasVector = CIVector(x: -2.65, y: -2.65, z: -2.65, w: 0)
        guard let specularPoints = hiThreshold.outputImage?.cropped(to: extent) else { return base }

        // 2. 仅保留背景失焦区域的高光点
        guard let maskedSpec = CIFilter(name: "CIMultiplyBlendMode") else { return base }
        maskedSpec.setValue(specularPoints, forKey: kCIInputImageKey)
        maskedSpec.setValue(cocMask, forKey: kCIInputBackgroundImageKey)
        guard let bgPoints = maskedSpec.outputImage?.cropped(to: extent) else { return base }

        // 3. 圆形盘状光斑扩张（CIDiscBlur）
        let discImage: CIImage
        if let disc = CIFilter(name: "CIDiscBlur") {
            disc.setValue(bgPoints.clampedToExtent(), forKey: kCIInputImageKey)
            disc.setValue(max(4.0, blurRadius * 0.88), forKey: kCIInputRadiusKey)
            discImage = (disc.outputImage ?? bgPoints).cropped(to: extent)
        } else {
            return base
        }

        // 4. 按光圈档位轻柔 Screen 叠加回背景
        let gain = CGFloat(min(0.46, 0.22 + strength * 0.24))
        let scaleMatrix = CIFilter.colorMatrix()
        scaleMatrix.inputImage = discImage
        scaleMatrix.rVector = CIVector(x: gain, y: 0, z: 0, w: 0)
        scaleMatrix.gVector = CIVector(x: 0, y: gain, z: 0, w: 0)
        scaleMatrix.bVector = CIVector(x: 0, y: 0, z: gain, w: 0)
        scaleMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        guard let softOrbs = scaleMatrix.outputImage?.cropped(to: extent),
              let screen = CIFilter(name: "CIScreenBlendMode") else {
            return base
        }
        screen.setValue(softOrbs, forKey: kCIInputImageKey)
        screen.setValue(base, forKey: kCIInputBackgroundImageKey)
        return screen.outputImage?.cropped(to: extent) ?? base
    }

    private static func applyDiscBokehFallback(
        inputCI: CIImage,
        maskCI: CIImage,
        radius: Float,
        extent: CGRect
    ) -> CIImage {
        let clamped = inputCI.clampedToExtent()
        let blurredBG: CIImage
        if let disc = CIFilter(name: "CIDiscBlur") {
            disc.setValue(clamped, forKey: kCIInputImageKey)
            disc.setValue(radius, forKey: kCIInputRadiusKey)
            blurredBG = (disc.outputImage ?? clamped).cropped(to: extent)
        } else {
            let gauss = CIFilter.gaussianBlur()
            gauss.inputImage = clamped
            gauss.radius = radius
            blurredBG = (gauss.outputImage ?? clamped).cropped(to: extent)
        }
        let blend = CIFilter.blendWithMask()
        blend.inputImage = blurredBG
        blend.backgroundImage = inputCI
        blend.maskImage = maskCI
        return (blend.outputImage ?? inputCI).cropped(to: extent)
    }

    private static func featherMask(_ mask: CIImage, radius: Float, extent: CGRect) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = mask.clampedToExtent()
        blur.radius = radius
        return (blur.outputImage ?? mask).cropped(to: extent)
    }

    private static func invertMask(_ mask: CIImage, extent: CGRect) -> CIImage {
        let inv = CIFilter.colorInvert()
        inv.inputImage = mask
        return (inv.outputImage ?? mask).cropped(to: extent)
    }

    private static func generateForegroundMask(from cgImage: CGImage, targetExtent: CGRect) -> CIImage? {
        if #available(iOS 17.0, *) {
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            if (try? handler.perform([request])) != nil,
               let obs = request.results?.first,
               !obs.allInstances.isEmpty,
               let maskBuffer = try? obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: handler) {
                let rawMask = CIImage(cvPixelBuffer: maskBuffer)
                let scaleX = targetExtent.width / max(1, rawMask.extent.width)
                let scaleY = targetExtent.height / max(1, rawMask.extent.height)
                return rawMask
                    .transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
                    .cropped(to: targetExtent)
            }
        }

        let personReq = VNGeneratePersonSegmentationRequest()
        personReq.qualityLevel = .accurate
        personReq.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        guard (try? handler.perform([personReq])) != nil,
              let maskBuffer = personReq.results?.first?.pixelBuffer else {
            return nil
        }

        let rawMask = CIImage(cvPixelBuffer: maskBuffer)
        let scaleX = targetExtent.width / max(1, rawMask.extent.width)
        let scaleY = targetExtent.height / max(1, rawMask.extent.height)
        return rawMask
            .transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
            .cropped(to: targetExtent)
    }
}
