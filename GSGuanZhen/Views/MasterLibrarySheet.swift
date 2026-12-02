import SwiftUI

/// GS 观帧 v5.1 构图辅助线 & 配方快捷面板
/// 彻底移除具名大师列表：以 GS 全域美学大脑为核心，提供纯粹的构图几何法则、AI 自动配片开关与一键胶片配方
struct MasterLibrarySheet: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var recipes = RecipeManager.shared
    @ObservedObject private var loc = LocalizationManager.shared
    var onOpenFullRecipes: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    private let guideAccent = GSTheme.lakePrimary
    private let optimalColor = GSTheme.lakeMist

    private let ruleColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                ScrollView {
                    VStack(spacing: 16) {
                        // 1. GS 全域美学引擎状态与开关卡片
                        universalEngineCard

                        // 2. 构图辅助线法则（8 档纯粹摄影几何）
                        compositionRulesSection

                        // 3. 快捷胶片配方（一键应用）
                        quickRecipesSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle(loc.t("构图与配方", en: "Composition & Recipes", ja: "構図とレシピ"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("完成", en: "Done", ja: "完了")) { dismiss() }
                        .foregroundColor(guideAccent)
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - 1. GS 全域美学大脑状态卡

    private var universalEngineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(optimalColor.opacity(0.20))
                        .frame(width: 40, height: 40)
                    Image(systemName: "sparkles")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(optimalColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(loc.t("GS 全域摄影美学引擎", en: "GS Universal Aesthetic", ja: "GS 全域美学エンジン"))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(camera.feedback.activeMaster.name)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(GSTheme.deepInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(GSTheme.lakeGradient)
                            .clipShape(Capsule())
                    }
                    Text(loc.t("融合全球摄影构图法则与千类场景感知，后台无声自动适配", en: "Silently fuses global composition grammar & 1000-class scene AI", ja: "世界の構図法則と千類シーン認識を自動で融合"))
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.68))
                        .lineLimit(2)
                }
            }

            Divider().background(Color.white.opacity(0.12))

            // 构图辅助线显示开关
            Toggle(isOn: $camera.isGridVisible) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("显示构图辅助线", en: "Composition Guides", ja: "構図ガイド表示"))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("实时绘制三分线、黄金螺旋与地平线基准", en: "Live rule-of-thirds, spiral & horizon overlays", ja: "三分割・黄金螺旋・水平ガイドをリアルタイム表示"))
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.58))
                }
            }
            .tint(guideAccent)

            // 可选 AI 自动配片开关（构图与色彩彻底解耦）
            Toggle(isOn: Binding(
                get: { camera.isAutoFilmLookEnabled && camera.selectedLUTID == nil },
                set: { newValue in
                    if newValue {
                        camera.selectedLUTID = nil
                        camera.isAutoFilmLookEnabled = true
                        camera.isMasterToneEnabled = true
                    } else {
                        camera.isAutoFilmLookEnabled = false
                    }
                    AcousticHapticEngine.shared.playDialTick()
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("AI 自动配片（智能 3D LUT）", en: "AI Auto Film Look", ja: "AI 自動フィルム配片"))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(loc.t("关闭时保持原片自然；开启后按场景自动推荐最佳胶片 LUT", en: "Off = Natural color; On = Scene-aware 3D LUT recommendation", ja: "オフ時はナチュラル、オン時はシーン別に最適LUTを適用"))
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.58))
                }
            }
            .tint(guideAccent)
        }
        .padding(14)
        .gsLiquidGlassCard(cornerRadius: 18, highlighted: true, tintOpacity: 0.48, shadowRadius: 12)
    }

    // MARK: - 2. 构图辅助线法则

    private var compositionRulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.t("构图辅助线法则", en: "COMPOSITION GRAMMAR", ja: "構図ガイド法則"))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.66))
                .padding(.horizontal, 4)

            LazyVGrid(columns: ruleColumns, spacing: 10) {
                ForEach(CompositionRule.allCases) { rule in
                    let isSelected = camera.preferredRule == rule
                    Button {
                        camera.masterSelection = .auto
                        camera.preferredRule = rule
                        AcousticHapticEngine.shared.playDialTick()
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: symbol(for: rule))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(isSelected ? GSTheme.deepInk : guideAccent)
                                .frame(width: 26, height: 26)
                                .background(
                                    Circle().fill(isSelected ? Color.white.opacity(0.28) : guideAccent.opacity(0.14))
                                )

                            VStack(alignment: .leading, spacing: 1) {
                                Text(rule.rawValue)
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(isSelected ? GSTheme.deepInk : .white)
                                Text(subtitle(for: rule))
                                    .font(.system(size: 10))
                                    .foregroundColor(isSelected ? GSTheme.deepInk.opacity(0.76) : .white.opacity(0.55))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(GSTheme.lakeGradient)
                            } else {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white.opacity(0.07))
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? optimalColor.opacity(0.85) : Color.white.opacity(0.12), lineWidth: 0.75)
                        )
                    }
                }
            }
        }
    }

    // MARK: - 3. 快捷胶片配方

    private var quickRecipesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(loc.t("快捷胶片配方", en: "QUICK FILM RECIPES", ja: "クイックレシピ"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.66))
                Spacer()
                if let onOpenFullRecipes {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onOpenFullRecipes()
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text(loc.t("管理 / 扫码", en: "Manage / QR", ja: "管理 / QR"))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(optimalColor)
                    }
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 9) {
                ForEach(recipes.allRecipes.prefix(6)) { recipe in
                    let lut = FilmLUTLibrary.lut(by: recipe.lutID)
                    let isSelected = camera.selectedLUTID == recipe.lutID && camera.aspectRatioMode == recipe.aspectRatio
                    Button {
                        camera.applyRecipe(recipe)
                        dismiss()
                    } label: {
                        HStack(spacing: 11) {
                            Circle()
                                .fill(
                                    Color(
                                        red: lut?.swatchR ?? 0.5,
                                        green: lut?.swatchG ?? 0.7,
                                        blue: lut?.swatchB ?? 0.85
                                    )
                                )
                                .frame(width: 14, height: 14)
                                .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 0.8))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(recipe.name)
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(lut?.localizedName ?? recipe.lutID) · \(recipe.aspectRatio.rawValue)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.62))
                                    .lineLimit(1)
                            }

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(optimalColor)
                            } else {
                                Text(loc.t("套用", en: "Apply", ja: "適用"))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(optimalColor)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(guideAccent.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .gsLiquidGlassCard(cornerRadius: 14, highlighted: isSelected, tintOpacity: 0.42, shadowRadius: 8)
                    }
                }
            }
        }
    }

    private func symbol(for rule: CompositionRule) -> String {
        switch rule {
        case .auto: return "sparkles"
        case .goldenSpiral: return "hurricane"
        case .negativeSpace: return "rectangle.inset.filled"
        case .frameInFrame: return "viewfinder"
        case .diagonal: return "line.diagonal"
        case .symmetry: return "align.horizontal.center"
        case .leadingLines: return "point.topleft.down.curvedto.point.bottomright.up"
        case .ruleOfThirds: return "grid"
        }
    }

    private func subtitle(for rule: CompositionRule) -> String {
        switch rule {
        case .auto: return loc.t("全域美学自动", en: "Auto Universal", ja: "全域自動")
        case .goldenSpiral: return loc.t("斐波那契螺旋", en: "Fibonacci", ja: "黄金螺旋")
        case .negativeSpace: return loc.t("呼吸感留白", en: "Breathing Room", ja: "余白美")
        case .frameInFrame: return loc.t("门窗纵深框景", en: "Depth Frame", ja: "額縁構図")
        case .diagonal: return loc.t("动态张力斜线", en: "Dynamic Slash", ja: "対角線")
        case .symmetry: return loc.t("中轴镜像平衡", en: "Center Axis", ja: "対称軸")
        case .leadingLines: return loc.t("透视汇聚引导", en: "Perspective", ja: "誘導線")
        case .ruleOfThirds: return loc.t("经典九宫焦点", en: "Classic 3×3", ja: "三分割")
        }
    }
}
