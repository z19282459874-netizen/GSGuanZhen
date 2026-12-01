import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit

/// 摄影师专属「配方（Recipe）」数据结构（100% 离线可序列化、可二维码/短码全球互传）
struct PhotographyRecipe: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var author: String
    var lutID: String
    var masterID: String?
    var aspectRatio: AspectRatioMode
    var watermarkStyle: WatermarkFrameStyle
    var optics: FilmOpticsSettings
    var isBuiltIn: Bool

    var shareCode: String {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(self) else { return "" }
        let b64 = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "GSFRAME://R1/\(b64)"
    }

    static func decode(from rawCode: String) -> PhotographyRecipe? {
        let trimmed = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("GSFRAME://R1/") else { return nil }
        var b64 = String(trimmed.dropFirst("GSFRAME://R1/".count))
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let pad = (4 - b64.count % 4) % 4
        if pad > 0 { b64 += String(repeating: "=", count: pad) }
        guard let data = Data(base64Encoded: b64),
              var decoded = try? JSONDecoder().decode(PhotographyRecipe.self, from: data) else {
            return nil
        }
        decoded.isBuiltIn = false
        return decoded
    }
}

/// 摄影配方管理器 + 极简黑白蓝瑞士二维码配方卡 PNG 渲染器 + 离线扫码解析器
final class RecipeManager: ObservableObject {
    static let shared = RecipeManager()

    @Published var userRecipes: [PhotographyRecipe] = []
    private let storageKey = "gs_frame_user_recipes_v4"
    private let ciContext = CIContext()

    let builtInRecipes: [PhotographyRecipe] = [
        PhotographyRecipe(
            id: "builtin_tokyo_neon",
            name: "东京夜雨 800T",
            author: "GS Studio",
            lutID: "cinestill_800t",
            masterID: "saul_leiter",
            aspectRatio: .xpan65x24,
            watermarkStyle: .xpanCinema,
            optics: FilmOpticsSettings(lutIntensity: 0.92, grainAmount: 0.24, halationAmount: 0.42, vignetteAmount: 0.24, warmthShift: -0.10),
            isBuiltIn: true
        ),
        PhotographyRecipe(
            id: "builtin_leica_street",
            name: "徕卡街头高反差黑白",
            author: "GS Studio",
            lutID: "leica_mono_hc",
            masterID: "cartier_bresson",
            aspectRatio: .leica3x2,
            watermarkStyle: .swissWhite,
            optics: FilmOpticsSettings(lutIntensity: 1.0, grainAmount: 0.30, halationAmount: 0.05, vignetteAmount: 0.22, warmthShift: 0.0),
            isBuiltIn: true
        ),
        PhotographyRecipe(
            id: "builtin_kyoto_airy",
            name: "京都日系空气感",
            author: "GS Studio",
            lutID: "japanese_airy",
            masterID: "rinko_kawauchi",
            aspectRatio: .full,
            watermarkStyle: .polaroidClassic,
            optics: FilmOpticsSettings(lutIntensity: 0.85, grainAmount: 0.14, halationAmount: 0.18, vignetteAmount: 0.08, warmthShift: -0.05),
            isBuiltIn: true
        ),
        PhotographyRecipe(
            id: "builtin_fuji_chrome",
            name: "富士 Classic Chrome 纪实",
            author: "GS Studio",
            lutID: "fuji_classic_chrome",
            masterID: "fan_ho",
            aspectRatio: .leica3x2,
            watermarkStyle: .darkroomBlack,
            optics: FilmOpticsSettings(lutIntensity: 0.94, grainAmount: 0.20, halationAmount: 0.12, vignetteAmount: 0.18, warmthShift: 0.04),
            isBuiltIn: true
        ),
        PhotographyRecipe(
            id: "builtin_wong_hk",
            name: "重庆森林青绿电影",
            author: "GS Studio",
            lutID: "wong_kar_wai",
            masterID: "fan_ho",
            aspectRatio: .cinema239,
            watermarkStyle: .xpanCinema,
            optics: FilmOpticsSettings(lutIntensity: 0.92, grainAmount: 0.26, halationAmount: 0.35, vignetteAmount: 0.28, warmthShift: -0.08),
            isBuiltIn: true
        ),
        PhotographyRecipe(
            id: "builtin_glacier_swiss",
            name: "GS 冰川极简建筑",
            author: "GS Studio",
            lutID: "glacier_swiss_blue",
            masterID: "andreas_gursky",
            aspectRatio: .square1x1,
            watermarkStyle: .swissWhite,
            optics: FilmOpticsSettings(lutIntensity: 0.90, grainAmount: 0.08, halationAmount: 0.06, vignetteAmount: 0.12, warmthShift: -0.08),
            isBuiltIn: true
        )
    ]

    private init() {
        loadUserRecipes()
    }

    var allRecipes: [PhotographyRecipe] {
        userRecipes + builtInRecipes
    }

    func saveRecipe(_ recipe: PhotographyRecipe) {
        if let idx = userRecipes.firstIndex(where: { $0.id == recipe.id }) {
            userRecipes[idx] = recipe
        } else {
            userRecipes.insert(recipe, at: 0)
        }
        persist()
    }

    func deleteRecipe(id: String) {
        userRecipes.removeAll { $0.id == id }
        persist()
    }

    @discardableResult
    func importFromCode(_ code: String) -> PhotographyRecipe? {
        guard var recipe = PhotographyRecipe.decode(from: code) else { return nil }
        recipe = PhotographyRecipe(
            id: "imp_\(UUID().uuidString.prefix(8))",
            name: recipe.name,
            author: recipe.author,
            lutID: recipe.lutID,
            masterID: recipe.masterID,
            aspectRatio: recipe.aspectRatio,
            watermarkStyle: recipe.watermarkStyle,
            optics: recipe.optics,
            isBuiltIn: false
        )
        saveRecipe(recipe)
        return recipe
    }

    /// 离线扫描任意图片中的 GSFRAME 二维码并解析配方
    func decodeRecipe(from image: UIImage) -> PhotographyRecipe? {
        guard let ciImage = CIImage(image: image),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: ciContext, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else {
            return nil
        }
        let features = detector.features(in: ciImage)
        for case let qr as CIQRCodeFeature in features {
            if let msg = qr.messageString, let recipe = PhotographyRecipe.decode(from: msg) {
                return recipe
            }
        }
        return nil
    }

    /// 生成可分享的极简黑白蓝瑞士「摄影配方卡片 PNG」（含真实可扫描二维码）
    func renderRecipeCard(for recipe: PhotographyRecipe) -> UIImage {
        let size = CGSize(width: 1080, height: 1440)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0

        let iceBlue = UIColor(red: 0.22, green: 0.71, blue: 1.00, alpha: 1.0)
        let inkBlack = UIColor(red: 0.05, green: 0.06, blue: 0.08, alpha: 1.0)
        let mutedGray = UIColor(red: 0.44, green: 0.48, blue: 0.54, alpha: 1.0)
        let hairline = UIColor(red: 0.88, green: 0.90, blue: 0.93, alpha: 1.0)

        let lutName = FilmLUTLibrary.lut(by: recipe.lutID)?.localizedName ?? recipe.lutID
        let masterName = recipe.masterID.flatMap { id in
            MasterPhotographyLibrary.allMasters.first(where: { $0.id == id })?.name
        } ?? "AI Auto Master"

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // 外框瑞士极简四角取景装饰
            let m: CGFloat = 68
            let cornerLen: CGFloat = 52
            inkBlack.setStroke()
            cg.setLineWidth(5)
            // 左上
            cg.move(to: CGPoint(x: m, y: m + cornerLen)); cg.addLine(to: CGPoint(x: m, y: m)); cg.addLine(to: CGPoint(x: m + cornerLen, y: m))
            // 右上
            cg.move(to: CGPoint(x: size.width - m - cornerLen, y: m)); cg.addLine(to: CGPoint(x: size.width - m, y: m)); cg.addLine(to: CGPoint(x: size.width - m, y: m + cornerLen))
            // 左下
            cg.move(to: CGPoint(x: m, y: size.height - m - cornerLen)); cg.addLine(to: CGPoint(x: m, y: size.height - m)); cg.addLine(to: CGPoint(x: m + cornerLen, y: size.height - m))
            // 右下
            cg.move(to: CGPoint(x: size.width - m - cornerLen, y: size.height - m)); cg.addLine(to: CGPoint(x: size.width - m, y: size.height - m)); cg.addLine(to: CGPoint(x: size.width - m, y: size.height - m - cornerLen))
            cg.strokePath()

            // 顶部品牌与冰川蓝聚焦环
            let dotC = CGPoint(x: 130, y: 155)
            iceBlue.setStroke()
            cg.setLineWidth(5)
            cg.strokeEllipse(in: CGRect(x: dotC.x - 16, y: dotC.y - 16, width: 32, height: 32))
            iceBlue.setFill()
            cg.fillEllipse(in: CGRect(x: dotC.x - 6, y: dotC.y - 6, width: 12, height: 12))

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 30, weight: .bold),
                .foregroundColor: inkBlack,
                .kern: 3.0
            ]
            "GS FRAME  //  RECIPE CARD".draw(at: CGPoint(x: 168, y: 136), withAttributes: brandAttrs)

            // 配方大标题
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 64, weight: .bold),
                .foregroundColor: inkBlack
            ]
            recipe.name.draw(in: CGRect(x: 112, y: 230, width: 856, height: 96), withAttributes: titleAttrs)

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .medium),
                .foregroundColor: iceBlue
            ]
            "BY \(recipe.author.uppercased())   ·   \(recipe.aspectRatio.badgeSubtitle)".draw(at: CGPoint(x: 114, y: 332), withAttributes: subAttrs)

            // 细分割线
            hairline.setFill()
            cg.fill(CGRect(x: 112, y: 396, width: 856, height: 2))

            // 参数明细表格
            let rows: [(String, String)] = [
                ("3D LUT", lutName),
                ("MASTER", masterName),
                ("FRAME", recipe.watermarkStyle.localizedName),
                ("LUT STRENGTH", "\(Int((recipe.optics.lutIntensity * 100).rounded()))%"),
                ("SILVER GRAIN", "\(Int((recipe.optics.grainAmount * 100).rounded()))%"),
                ("HALATION", "\(Int((recipe.optics.halationAmount * 100).rounded()))%"),
                ("VIGNETTE", "\(Int((recipe.optics.vignetteAmount * 100).rounded()))%")
            ]

            let keyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 24, weight: .semibold),
                .foregroundColor: mutedGray,
                .kern: 1.5
            ]
            let valAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                .foregroundColor: inkBlack
            ]

            var curY: CGFloat = 436
            for (k, v) in rows {
                k.draw(at: CGPoint(x: 114, y: curY), withAttributes: keyAttrs)
                let vSize = v.size(withAttributes: valAttrs)
                v.draw(at: CGPoint(x: 966 - vSize.width, y: curY - 3), withAttributes: valAttrs)
                hairline.setFill()
                cg.fill(CGRect(x: 114, y: curY + 46, width: 852, height: 1.5))
                curY += 72
            }

            // 底部高清二维码区
            if let qrImage = generateQRCode(from: recipe.shareCode, size: 280) {
                let qrRect = CGRect(x: 114, y: 1015, width: 270, height: 270)
                qrImage.draw(in: qrRect)
            }

            let scanTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 32, weight: .bold),
                .foregroundColor: inkBlack
            ]
            let scanBodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .regular),
                .foregroundColor: mutedGray
            ]
            "SCAN TO IMPORT".draw(at: CGPoint(x: 424, y: 1060), withAttributes: scanTitleAttrs)
            "Open GS Frame → Recipes → Import QR\n100% Offline Instant Film Grade".draw(
                in: CGRect(x: 424, y: 1114, width: 540, height: 110),
                withAttributes: scanBodyAttrs
            )

            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 20, weight: .bold),
                .foregroundColor: iceBlue
            ]
            "GS 观帧 · GS FRAME v4.0".draw(at: CGPoint(x: 424, y: 1236), withAttributes: badgeAttrs)
        }
    }

    private func generateQRCode(from text: String, size: CGFloat) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scale = size / max(1, output.extent.width)
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private func loadUserRecipes() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([PhotographyRecipe].self, from: data) else {
            return
        }
        userRecipes = saved
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(userRecipes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
