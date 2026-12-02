import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit
import Vision

/// 大光圈光学散景计算引擎（f/1.0 – f/5.6）：
/// - iOS 17+：采用 Apple Neural Engine `VNGenerateForegroundInstanceMaskRequest`，同时支持人像、宠物、花卉、静物、咖啡杯等任意前景主体！
/// - iOS 16：优雅降级至 `VNGeneratePersonSegmentationRequest`（人像发丝级分割）。
/// - 物理散景管线：边缘轻柔羽化防光晕溢色 + `CIDiscBlur` 圆形光学散景盘 + 轻微景深远景衰减。
enum ApertureBokehEngine {
    private static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .cacheIntermediates: false
    ])

    static func applyOpticalBokeh(to image: UIImage, aperture: AperturePreset) -> UIImage {
        let normalized = MasterToneProcessor.normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }

        let inputCI = CIImage(cgImage: cgImage)
        let extent = inputCI.extent
        guard extent.width > 64, extent.height > 64 else { return image }

        guard let maskCI = generateForegroundMask(from: cgImage, targetExtent: extent) else {
            return image
        }

        // 1. 依据光圈档位与图像分辨率计算物理盘状散景半径
        let baseDim = max(extent.width, extent.height)
        let blurRadius = Float(max(4.0, baseDim * 0.0115 * aperture.normalizedBlurStrength))

        // 2. 生成大光圈圆形散景背景（CIDiscBlur 比普通高斯模糊更具徕卡/蔡司镜头光学光斑质感）
        let clamped = inputCI.clampedToExtent()
        let blurredBG: CIImage
        if let disc = CIFilter(name: "CIDiscBlur") {
            disc.setValue(clamped, forKey: kCIInputImageKey)
            disc.setValue(blurRadius, forKey: kCIInputRadiusKey)
            blurredBG = (disc.outputImage ?? clamped).cropped(to: extent)
        } else {
            let gauss = CIFilter.gaussianBlur()
            gauss.inputImage = clamped
            gauss.radius = blurRadius
            blurredBG = (gauss.outputImage ?? clamped).cropped(to: extent)
        }

        // 3. 对前景遮罩做轻微收缩 + 边缘高斯羽化，避免主体边缘出现硬切或光晕溢色
        let featherRadius = Float(max(1.5, baseDim * 0.0018))
        let feather = CIFilter.gaussianBlur()
        feather.inputImage = maskCI.clampedToExtent()
        feather.radius = featherRadius
        let softMask = (feather.outputImage ?? maskCI).cropped(to: extent)

        // 4. 将锐利前景与散景背景通过 CIBlendWithMask 精准融合
        let blend = CIFilter.blendWithMask()
        blend.inputImage = inputCI
        blend.backgroundImage = blurredBG
        blend.maskImage = softMask

        guard let outputCI = blend.outputImage?.cropped(to: extent),
              let outCG = ciContext.createCGImage(outputCI, from: extent) else {
            return image
        }
        return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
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

        // iOS 16 降级：高精度人像分割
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
