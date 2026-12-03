import Foundation
import UIKit

/// 4 款全球高定水印相框风格
enum WatermarkFrameStyle: String, CaseIterable, Identifiable, Codable {
    case none = "none"
    case swissWhite = "swiss_white"
    case darkroomBlack = "darkroom_black"
    case polaroidClassic = "polaroid_classic"
    case xpanCinema = "xpan_cinema"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .none: return loc.t("无相框", en: "No Frame", ja: "フレームなし")
        case .swissWhite: return loc.t("瑞士纯白极简", en: "Swiss White", ja: "スイスホワイト")
        case .darkroomBlack: return loc.t("黑底胶片暗房", en: "Darkroom Black", ja: "暗室ブラック")
        case .polaroidClassic: return loc.t("经典拍立得留白", en: "Polaroid", ja: "ポラロイド")
        case .xpanCinema: return loc.t("XPan 宽幅铭牌", en: "XPan Cinema", ja: "XPan シネマ")
        }
    }

    var next: WatermarkFrameStyle {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .none }
        return all[(idx + 1) % all.count]
    }
}

/// 拍摄成片元数据快照（供相框水印与拍后 AI 复盘卡片共享）
struct CapturedPhotoMetadata: Equatable {
    let deviceName: String
    let focalLengthMM: Int
    let aperture: String
    let shutterSpeed: String
    let iso: Int
    let masterName: String
    let lutName: String
    let compositionScore: Int
    let masterCritique: String
    let aspectRatio: AspectRatioMode
    let timestamp: Date

    var exifSummary: String {
        "\(focalLengthMM)mm  \(aperture)  \(shutterSpeed)  ISO \(iso)"
    }
}

/// 瑞士极简黑白蓝高定相框水印渲染器
enum WatermarkRenderer {
    static func render(
        image: UIImage,
        style: WatermarkFrameStyle,
        metadata: CapturedPhotoMetadata
    ) -> UIImage {
        guard style != .none else { return image }

        let imgW = image.size.width * image.scale
        let imgH = image.size.height * image.scale
        let isLandscape = imgW > imgH * 1.05
        // 横屏成片以短边加权作为排版基准，确保 4:3 / 16:9 / XPan 65:24 宽幅留白优雅克制、绝不臃肿
        let baseUnit = isLandscape ? max(imgH * 1.22, imgW * 0.72) : max(imgW, imgH)

        let sidePad: CGFloat
        let topPad: CGFloat
        let bottomPad: CGFloat
        let bgColor: UIColor
        let primaryText: UIColor
        let secondaryText: UIColor
        let iceAccent = UIColor(red: 0.22, green: 0.71, blue: 1.00, alpha: 1.0)
        let dividerColor: UIColor

        switch style {
        case .none:
            return image
        case .swissWhite:
            sidePad = round(baseUnit * 0.032)
            topPad = round(baseUnit * 0.032)
            bottomPad = round(baseUnit * 0.135)
            bgColor = .white
            primaryText = UIColor(red: 0.05, green: 0.06, blue: 0.08, alpha: 1.0)
            secondaryText = UIColor(red: 0.42, green: 0.46, blue: 0.52, alpha: 1.0)
            dividerColor = UIColor(red: 0.86, green: 0.89, blue: 0.93, alpha: 1.0)
        case .darkroomBlack:
            sidePad = round(baseUnit * 0.036)
            topPad = round(baseUnit * 0.036)
            bottomPad = round(baseUnit * 0.140)
            bgColor = UIColor(red: 0.05, green: 0.06, blue: 0.08, alpha: 1.0)
            primaryText = UIColor(white: 0.96, alpha: 1.0)
            secondaryText = UIColor(white: 0.58, alpha: 1.0)
            dividerColor = UIColor(white: 0.22, alpha: 1.0)
        case .polaroidClassic:
            sidePad = round(baseUnit * 0.055)
            topPad = round(baseUnit * 0.058)
            bottomPad = round(baseUnit * 0.220)
            bgColor = UIColor(red: 0.985, green: 0.985, blue: 0.98, alpha: 1.0)
            primaryText = UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
            secondaryText = UIColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1.0)
            dividerColor = UIColor(red: 0.88, green: 0.90, blue: 0.92, alpha: 1.0)
        case .xpanCinema:
            sidePad = round(baseUnit * 0.028)
            topPad = round(baseUnit * 0.075)
            bottomPad = round(baseUnit * 0.125)
            bgColor = UIColor(red: 0.04, green: 0.05, blue: 0.07, alpha: 1.0)
            primaryText = UIColor(white: 0.96, alpha: 1.0)
            secondaryText = UIColor(white: 0.62, alpha: 1.0)
            dividerColor = UIColor(red: 0.22, green: 0.71, blue: 1.00, alpha: 0.35)
        }

        let canvasSize = CGSize(width: imgW + sidePad * 2, height: imgH + topPad + bottomPad)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0

        return UIGraphicsImageRenderer(size: canvasSize, format: format).image { ctx in
            let cg = ctx.cgContext
            bgColor.setFill()
            cg.fill(CGRect(origin: .zero, size: canvasSize))

            // 1. 绘制照片本体
            let photoRect = CGRect(x: sidePad, y: topPad, width: imgW, height: imgH)
            image.draw(in: photoRect)

            // 极细照片内框线
            dividerColor.setStroke()
            cg.setLineWidth(max(1.0, baseUnit * 0.0008))
            cg.stroke(photoRect)

            // 2. XPan 顶部胶片齿孔/铭文点缀
            if style == .xpanCinema {
                let topLabelFont = UIFont.monospacedSystemFont(ofSize: max(18, baseUnit * 0.015), weight: .semibold)
                let topAttrs: [NSAttributedString.Key: Any] = [
                    .font: topLabelFont,
                    .foregroundColor: secondaryText,
                    .kern: 3.0
                ]
                let topStr = "GS FRAME  //  \(metadata.aspectRatio.rawValue)  //  \(metadata.lutName.uppercased())"
                let topSize = topStr.size(withAttributes: topAttrs)
                topStr.draw(
                    at: CGPoint(x: (canvasSize.width - topSize.width) / 2.0, y: (topPad - topSize.height) / 2.0),
                    withAttributes: topAttrs
                )
            }

            // 3. 底部瑞士极简精密参数排版
            let footerTop = topPad + imgH
            let footerCenterY = footerTop + bottomPad * 0.50
            let titleSize = max(24, baseUnit * (style == .polaroidClassic ? 0.025 : 0.022))
            let subSize = max(18, baseUnit * 0.0155)

            let brandFont = UIFont.systemFont(ofSize: titleSize, weight: .bold)
            let deviceFont = UIFont.systemFont(ofSize: subSize, weight: .medium)
            let exifFont = UIFont.monospacedSystemFont(ofSize: subSize, weight: .semibold)

            let brandStr = LocalizationManager.shared.watermarkBrand
            let leftSubStr = "\(metadata.deviceName)  ·  \(metadata.masterName)"
            let rightMainStr = metadata.exifSummary

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy.MM.dd"
            let dateStr = formatter.string(from: metadata.timestamp)
            let rightSubStr = "\(metadata.lutName)  ·  \(dateStr)"

            if style == .polaroidClassic {
                // 拍立得居中雅致留白排版
                let pStyle = NSMutableParagraphStyle()
                pStyle.alignment = .center
                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: brandFont,
                    .foregroundColor: primaryText,
                    .paragraphStyle: pStyle,
                    .kern: 2.0
                ]
                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: exifFont,
                    .foregroundColor: secondaryText,
                    .paragraphStyle: pStyle
                ]
                let accentAttrs: [NSAttributedString.Key: Any] = [
                    .font: deviceFont,
                    .foregroundColor: iceAccent,
                    .paragraphStyle: pStyle
                ]

                let tRect = CGRect(x: sidePad, y: footerCenterY - titleSize * 1.35, width: imgW, height: titleSize * 1.4)
                brandStr.draw(in: tRect, withAttributes: titleAttrs)

                let mRect = CGRect(x: sidePad, y: footerCenterY + titleSize * 0.05, width: imgW, height: subSize * 1.4)
                leftSubStr.draw(in: mRect, withAttributes: accentAttrs)

                let eRect = CGRect(x: sidePad, y: footerCenterY + titleSize * 0.85, width: imgW, height: subSize * 1.4)
                "\(rightMainStr)   \(dateStr)".draw(in: eRect, withAttributes: subAttrs)
            } else {
                // 瑞士极简左右对齐排版（左侧品牌+冰蓝取景标+机型大师，右侧精确 EXIF+LUT）
                let dotR = max(6.0, titleSize * 0.24)
                let dotCenter = CGPoint(x: sidePad + dotR, y: footerCenterY - subSize * 0.45)

                // 冰川浅蓝聚焦环徽标
                iceAccent.setStroke()
                cg.setLineWidth(max(2.0, dotR * 0.35))
                cg.strokeEllipse(in: CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2))
                iceAccent.setFill()
                cg.fillEllipse(in: CGRect(x: dotCenter.x - dotR * 0.38, y: dotCenter.y - dotR * 0.38, width: dotR * 0.76, height: dotR * 0.76))

                let leftX = sidePad + dotR * 2.8
                let brandAttrs: [NSAttributedString.Key: Any] = [
                    .font: brandFont,
                    .foregroundColor: primaryText,
                    .kern: 1.5
                ]
                let leftSubAttrs: [NSAttributedString.Key: Any] = [
                    .font: deviceFont,
                    .foregroundColor: secondaryText
                ]
                brandStr.draw(at: CGPoint(x: leftX, y: footerCenterY - titleSize * 1.05), withAttributes: brandAttrs)
                leftSubStr.draw(at: CGPoint(x: leftX, y: footerCenterY + subSize * 0.18), withAttributes: leftSubAttrs)

                // 右侧 EXIF 参数
                let rightMainAttrs: [NSAttributedString.Key: Any] = [
                    .font: exifFont,
                    .foregroundColor: primaryText
                ]
                let rightSubAttrs: [NSAttributedString.Key: Any] = [
                    .font: deviceFont,
                    .foregroundColor: secondaryText
                ]
                let rmSize = rightMainStr.size(withAttributes: rightMainAttrs)
                let rsSize = rightSubStr.size(withAttributes: rightSubAttrs)

                let rightEdge = canvasSize.width - sidePad
                rightMainStr.draw(at: CGPoint(x: rightEdge - rmSize.width, y: footerCenterY - subSize * 1.15), withAttributes: rightMainAttrs)
                rightSubStr.draw(at: CGPoint(x: rightEdge - rsSize.width, y: footerCenterY + subSize * 0.22), withAttributes: rightSubAttrs)
            }
        }
    }
}
