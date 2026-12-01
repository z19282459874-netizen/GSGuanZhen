import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// 世界摄影大师影调引擎：提供 CoreImage 成片无损调色 + 60fps 硬件加速实时取景预览
enum MasterToneProcessor {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 对拍摄成片施加大师专属 CoreImage 影调（纯离线端侧硬件渲染）
    static func applyTone(to image: UIImage, preset: MasterTonePreset) -> UIImage {
        guard preset != .natural else { return image }

        // 先规范方向，确保滤镜坐标与最终像素方向一致
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return image }
        var ciImage = CIImage(cgImage: cgImage)
        let extent = ciImage.extent

        switch preset {
        case .natural:
            return image

        case .adamsNoir:
            // 安塞尔·亚当斯 / 布列松：区域曝光法高反差银盐黑白 + 轻暗角
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectNoir")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: 0.01, contrast: 1.24)
            ciImage = applyVignette(ciImage, intensity: 0.55, radius: 1.8)

        case .fanHoNoir:
            // 何藩 / 布兰特：暖棕暗调戏剧黑白，强光影反差
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectNoir")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: -0.04, contrast: 1.32)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5600, y: 0))
            ciImage = applyVignette(ciImage, intensity: 0.85, radius: 1.6)

        case .silverMinimal:
            // 杉本博司 / 斯蒂格利茨：柔和平滑的极简银盐灰阶
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectMono")
            ciImage = applyColorControls(ciImage, saturation: 0, brightness: 0.03, contrast: 1.06)

        case .inkWash:
            // 郎静山：东方水墨淡青灰，低饱和清雅意境
            ciImage = applyColorControls(ciImage, saturation: 0.28, brightness: 0.04, contrast: 1.08)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7200, y: 12))
            ciImage = applyVignette(ciImage, intensity: 0.35, radius: 2.0)

        case .japaneseAiry:
            // 川内伦子 / 岩合光昭：日系清透空气感，微冷提亮柔反差
            ciImage = applyColorControls(ciImage, saturation: 0.86, brightness: 0.07, contrast: 0.94)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7000, y: 6))

        case .kodachrome:
            // 索尔·莱特：柯达克罗姆经典暖胶片，浓郁醇厚
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectChrome")
            ciImage = applyColorControls(ciImage, saturation: 1.15, brightness: -0.01, contrast: 1.14)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5750, y: -4))
            ciImage = applyVignette(ciImage, intensity: 0.45, radius: 1.8)

        case .warmFilm:
            // 伦勃朗 / 欧文·佩恩：温暖油画质感
            ciImage = applyColorControls(ciImage, saturation: 0.96, brightness: -0.02, contrast: 1.12)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5650, y: -6))
            ciImage = applyVignette(ciImage, intensity: 0.55, radius: 1.7)

        case .turnerGold:
            // 透纳：戏剧霞光暖金色调
            ciImage = applyColorControls(ciImage, saturation: 1.18, brightness: 0.02, contrast: 1.15)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5200, y: -10))

        case .shinkaiSky:
            // 新海诚流派：通透晴空青蓝，高对比通透感
            ciImage = applyColorControls(ciImage, saturation: 1.24, brightness: 0.04, contrast: 1.12)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7400, y: 8))

        case .coastalVivid:
            // 彼得·里克 / 国家地理：自然鲜活通透
            ciImage = applyColorControls(ciImage, saturation: 1.20, brightness: 0.01, contrast: 1.14)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 6800, y: 4))

        case .nordicEpic:
            // 马克斯·里夫 / 格尔斯基：冷静史诗德味冷灰蓝
            ciImage = applyColorControls(ciImage, saturation: 0.84, brightness: -0.02, contrast: 1.18)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7600, y: 6))
            ciImage = applyVignette(ciImage, intensity: 0.4, radius: 1.9)

        case .kennaMist:
            // 迈克尔·肯纳：迷雾静谧冷灰调
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectFade")
            ciImage = applyColorControls(ciImage, saturation: 0.35, brightness: 0.03, contrast: 1.05)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 7500, y: 8))

        case .cinematicTealOrange:
            // 安妮·莱博维茨：好莱坞电影青橙影调
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectProcess")
            ciImage = applyColorControls(ciImage, saturation: 1.06, brightness: -0.02, contrast: 1.15)
            ciImage = applyVignette(ciImage, intensity: 0.45, radius: 1.9)

        case .morandiMuted:
            // 乔治·莫兰迪：高级灰低饱和静物影调
            ciImage = applyPhotoEffect(ciImage, name: "CIPhotoEffectFade")
            ciImage = applyColorControls(ciImage, saturation: 0.65, brightness: 0.02, contrast: 0.96)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 6100, y: -3))

        case .wesPastel:
            // 韦斯·安德森：复古粉彩暖调电影感
            ciImage = applyColorControls(ciImage, saturation: 1.14, brightness: 0.05, contrast: 0.96)
            ciImage = applyTemperature(ciImage, neutral: CIVector(x: 5800, y: -12))
        }

        guard let outputCG = ciContext.createCGImage(ciImage, from: extent) else {
            return normalized
        }
        return UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)
    }

    // MARK: - CoreImage 滤镜辅助

    private static func applyPhotoEffect(_ image: CIImage, name: String) -> CIImage {
        guard let filter = CIFilter(name: name) else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage ?? image
    }

    private static func applyColorControls(
        _ image: CIImage,
        saturation: Float,
        brightness: Float,
        contrast: Float
    ) -> CIImage {
        let filter = CIFilter.colorControls()
        filter.inputImage = image
        filter.saturation = saturation
        filter.brightness = brightness
        filter.contrast = contrast
        return filter.outputImage ?? image
    }

    private static func applyTemperature(_ image: CIImage, neutral: CIVector) -> CIImage {
        guard let filter = CIFilter(name: "CITemperatureAndTint") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(neutral, forKey: "inputNeutral")
        filter.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
        return filter.outputImage ?? image
    }

    private static func applyVignette(_ image: CIImage, intensity: Float, radius: Float) -> CIImage {
        let filter = CIFilter.vignette()
        filter.inputImage = image
        filter.intensity = intensity
        filter.radius = radius
        return filter.outputImage ?? image
    }

    private static func normalizeOrientation(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}

// MARK: - 60fps 硬件加速实时大师影调预览修饰符

struct MasterTonePreviewModifier: ViewModifier {
    let preset: MasterTonePreset
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if !isEnabled || preset == .natural {
            content
        } else {
            let params = previewParams(for: preset)
            content
                .saturation(params.saturation)
                .contrast(params.contrast)
                .brightness(params.brightness)
                .overlay(
                    params.tintColor
                        .opacity(params.tintOpacity)
                        .blendMode(.softLight)
                        .allowsHitTesting(false)
                )
        }
    }

    private struct PreviewParams {
        let saturation: Double
        let contrast: Double
        let brightness: Double
        let tintColor: Color
        let tintOpacity: Double
    }

    private func previewParams(for preset: MasterTonePreset) -> PreviewParams {
        switch preset {
        case .natural:
            return PreviewParams(saturation: 1, contrast: 1, brightness: 0, tintColor: .clear, tintOpacity: 0)
        case .adamsNoir:
            return PreviewParams(saturation: 0, contrast: 1.24, brightness: 0.0, tintColor: .black, tintOpacity: 0.08)
        case .fanHoNoir:
            return PreviewParams(saturation: 0, contrast: 1.32, brightness: -0.04, tintColor: Color(red: 0.35, green: 0.25, blue: 0.15), tintOpacity: 0.16)
        case .silverMinimal:
            return PreviewParams(saturation: 0, contrast: 1.06, brightness: 0.03, tintColor: .white, tintOpacity: 0.04)
        case .inkWash:
            return PreviewParams(saturation: 0.30, contrast: 1.08, brightness: 0.03, tintColor: Color(red: 0.25, green: 0.55, blue: 0.52), tintOpacity: 0.18)
        case .japaneseAiry:
            return PreviewParams(saturation: 0.86, contrast: 0.94, brightness: 0.06, tintColor: Color(red: 0.72, green: 0.88, blue: 0.98), tintOpacity: 0.18)
        case .kodachrome:
            return PreviewParams(saturation: 1.15, contrast: 1.14, brightness: -0.01, tintColor: Color(red: 0.92, green: 0.54, blue: 0.28), tintOpacity: 0.18)
        case .warmFilm:
            return PreviewParams(saturation: 0.96, contrast: 1.12, brightness: -0.02, tintColor: Color(red: 0.88, green: 0.66, blue: 0.38), tintOpacity: 0.18)
        case .turnerGold:
            return PreviewParams(saturation: 1.18, contrast: 1.14, brightness: 0.01, tintColor: Color(red: 0.98, green: 0.72, blue: 0.28), tintOpacity: 0.22)
        case .shinkaiSky:
            return PreviewParams(saturation: 1.24, contrast: 1.12, brightness: 0.03, tintColor: Color(red: 0.25, green: 0.65, blue: 0.98), tintOpacity: 0.18)
        case .coastalVivid:
            return PreviewParams(saturation: 1.20, contrast: 1.12, brightness: 0.01, tintColor: Color(red: 0.18, green: 0.62, blue: 0.85), tintOpacity: 0.12)
        case .nordicEpic:
            return PreviewParams(saturation: 0.84, contrast: 1.18, brightness: -0.02, tintColor: Color(red: 0.28, green: 0.48, blue: 0.68), tintOpacity: 0.20)
        case .kennaMist:
            return PreviewParams(saturation: 0.35, contrast: 1.04, brightness: 0.03, tintColor: Color(red: 0.60, green: 0.74, blue: 0.84), tintOpacity: 0.18)
        case .cinematicTealOrange:
            return PreviewParams(saturation: 1.06, contrast: 1.15, brightness: -0.02, tintColor: Color(red: 0.18, green: 0.62, blue: 0.64), tintOpacity: 0.18)
        case .morandiMuted:
            return PreviewParams(saturation: 0.65, contrast: 0.96, brightness: 0.02, tintColor: Color(red: 0.78, green: 0.72, blue: 0.66), tintOpacity: 0.20)
        case .wesPastel:
            return PreviewParams(saturation: 1.14, contrast: 0.96, brightness: 0.04, tintColor: Color(red: 0.96, green: 0.70, blue: 0.66), tintOpacity: 0.20)
        }
    }
}

extension View {
    func masterTonePreview(preset: MasterTonePreset, isEnabled: Bool) -> some View {
        modifier(MasterTonePreviewModifier(preset: preset, isEnabled: isEnabled))
    }
}
