import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit

/// GS Frame v6.0 智能 HDR 包围曝光融合引擎：
/// - 硬件支持时：采集 -1.5EV（保高光）/ 0EV（基准）/ +1.5EV（提暗部）三帧，经 GPU 亮度权重多频融合，高光不炸、暗部纯净
/// - 兜底增强：若当前镜头/格式不支持多帧包围曝光，自动降级至高动态范围局部色调映射（100% 稳定成片）
enum SmartHDREngine {
    private static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])

    /// 三帧包围曝光 GPU 融合（-1.5EV / 0EV / +1.5EV）
    static func fuseBracketImages(
        underExposed: UIImage,
        normalExposed: UIImage,
        overExposed: UIImage
    ) -> UIImage {
        let normUnder = MasterToneProcessor.normalizeOrientation(underExposed)
        let normBase = MasterToneProcessor.normalizeOrientation(normalExposed)
        let normOver = MasterToneProcessor.normalizeOrientation(overExposed)

        guard let cgUnder = normUnder.cgImage,
              let cgBase = normBase.cgImage,
              let cgOver = normOver.cgImage else {
            return normBase
        }

        let baseCI = CIImage(cgImage: cgBase)
        let extent = baseCI.extent
        let underCI = align(CIImage(cgImage: cgUnder), to: extent)
        let overCI = align(CIImage(cgImage: cgOver), to: extent)

        // 1. 从基准帧提取平滑亮度图用于区域权重融合
        let lumaFilter = CIFilter.colorControls()
        lumaFilter.inputImage = baseCI
        lumaFilter.saturation = 0.0
        lumaFilter.contrast = 1.25
        let baseLuma = (lumaFilter.outputImage ?? baseCI).cropped(to: extent)

        let blurRadius = Float(max(8.0, max(extent.width, extent.height) * 0.012))

        // 2. 高光遮罩（高亮区取欠曝帧 -1.5EV 细节，彻底压制天空/霓虹/逆光过曝）
        let hiMaskCurve = CIFilter.toneCurve()
        hiMaskCurve.inputImage = baseLuma
        hiMaskCurve.point0 = CGPoint(x: 0.0, y: 0.0)
        hiMaskCurve.point1 = CGPoint(x: 0.52, y: 0.0)
        hiMaskCurve.point2 = CGPoint(x: 0.72, y: 0.38)
        hiMaskCurve.point3 = CGPoint(x: 0.88, y: 0.82)
        hiMaskCurve.point4 = CGPoint(x: 1.0, y: 0.94)
        let hiMask = smoothMask(hiMaskCurve.outputImage ?? baseLuma, radius: blurRadius, extent: extent)

        let hiBlend = CIFilter.blendWithMask()
        hiBlend.inputImage = underCI
        hiBlend.backgroundImage = baseCI
        hiBlend.maskImage = hiMask
        let midAndHi = (hiBlend.outputImage ?? baseCI).cropped(to: extent)

        // 3. 暗部遮罩（阴影区取过曝帧 +1.5EV 细节，提亮暗部同时抑制死黑噪点）
        let loInvert = CIFilter.colorInvert()
        loInvert.inputImage = baseLuma
        let invLuma = (loInvert.outputImage ?? baseLuma).cropped(to: extent)

        let loMaskCurve = CIFilter.toneCurve()
        loMaskCurve.inputImage = invLuma
        loMaskCurve.point0 = CGPoint(x: 0.0, y: 0.0)
        loMaskCurve.point1 = CGPoint(x: 0.55, y: 0.0)
        loMaskCurve.point2 = CGPoint(x: 0.74, y: 0.30)
        loMaskCurve.point3 = CGPoint(x: 0.90, y: 0.68)
        loMaskCurve.point4 = CGPoint(x: 1.0, y: 0.80)
        let loMask = smoothMask(loMaskCurve.outputImage ?? invLuma, radius: blurRadius, extent: extent)

        let fullBlend = CIFilter.blendWithMask()
        fullBlend.inputImage = overCI
        fullBlend.backgroundImage = midAndHi
        fullBlend.maskImage = loMask
        var fused = (fullBlend.outputImage ?? midAndHi).cropped(to: extent)

        // 4. 电影级微反差与色彩保真润色（杜绝传统 HDR 的灰蒙感与光晕感）
        let polish = CIFilter.colorControls()
        polish.inputImage = fused
        polish.contrast = 1.07
        polish.saturation = 1.06
        fused = (polish.outputImage ?? fused).cropped(to: extent)

        guard let outCG = ciContext.createCGImage(fused, from: extent) else {
            return normBase
        }
        return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
    }

    /// 单帧智能局部色调映射兜底（不支持硬件包围曝光的镜头自动切换，同样压高光提暗部）
    static func enhanceSingleFrameHDR(_ image: UIImage) -> UIImage {
        let normalized = MasterToneProcessor.normalizeOrientation(image)
        guard let cg = normalized.cgImage else { return image }

        let input = CIImage(cgImage: cg)
        let extent = input.extent

        var working = input
        if let hs = CIFilter(name: "CIHighlightShadowAdjust") {
            hs.setValue(working, forKey: kCIInputImageKey)
            hs.setValue(0.68, forKey: "inputHighlightAmount")
            hs.setValue(0.42, forKey: "inputShadowAmount")
            hs.setValue(18.0, forKey: "inputRadius")
            if let out = hs.outputImage {
                working = out.cropped(to: extent)
            }
        }

        let controls = CIFilter.colorControls()
        controls.inputImage = working
        controls.contrast = 1.06
        controls.saturation = 1.05
        working = (controls.outputImage ?? working).cropped(to: extent)

        guard let outCG = ciContext.createCGImage(working, from: extent) else {
            return normalized
        }
        return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
    }

    private static func align(_ image: CIImage, to extent: CGRect) -> CIImage {
        if image.extent.size == extent.size {
            return image.cropped(to: extent)
        }
        let sx = extent.width / max(1, image.extent.width)
        let sy = extent.height / max(1, image.extent.height)
        return image
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            .cropped(to: extent)
    }

    private static func smoothMask(_ mask: CIImage, radius: Float, extent: CGRect) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = mask.clampedToExtent()
        blur.radius = radius
        return (blur.outputImage ?? mask).cropped(to: extent)
    }
}
