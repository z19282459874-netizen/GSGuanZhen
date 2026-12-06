import SwiftUI

/// GS 观帧 / GS Frame v8.1 分块拍摄风格与 34 套实拍模板指引中心
/// 彻底取消黄金分割线等静态构图线入口，采用「两级分块画廊（6 大题材分块 → 专属实拍模板与三步口诀）」架构，
/// 视觉严格遵循「银灰通透液态玻璃 × 克制冰川浅蓝 (8%–12%)」旗舰工业美学。
struct MasterLibrarySheet: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var recipes = RecipeManager.shared
    @ObservedObject private var settings = AppSettingsStore.shared
    @ObservedObject private var loc = LocalizationManager.shared
    var onOpenFullRecipes: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    private let domainColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var activeManualTemplate: MasterStyle? {
        camera.masterSelection.manualMaster
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        // 1. AI 全自动识别与参数同步控制卡
                        autoDirectorCard

                        // 2. 最近常用拍摄模板快捷条（使用过模板后自动显现）
                        if !recentTemplates.isEmpty {
                            recentTemplatesStrip
                        }

                        // 3. 6 大核心拍摄风格分块（点进任意分块展开全部模板指引）
                        styleBlocksGridSection

                        // 4. 快捷胶片配方入口（轻量置底，不喧宾夺主）
                        quickRecipesSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle(loc.t("拍摄风格与模板", en: "Shooting Styles", ja: "撮影スタイル"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("完成", en: "Done", ja: "完了")) { dismiss() }
                        .foregroundColor(GSTheme.lakeMist)
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var recentTemplates: [MasterStyle] {
        settings.recentTemplateIDs.compactMap { MasterPhotographyLibrary.master(by: $0) }
    }

    // MARK: - 1. AI 全自动识别与模板参数同步卡

    private var autoDirectorCard: some View {
        let isAuto = camera.masterSelection.isAuto

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(isAuto ? GSTheme.lakePrimary.opacity(0.18) : Color.white.opacity(0.08))
                        .frame(width: 40, height: 40)
                    Image(systemName: isAuto ? "sparkles" : (activeManualTemplate?.domain.symbolName ?? "sparkles"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(isAuto ? GSTheme.lakeMist : GSTheme.silverHighlight)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(isAuto
                             ? loc.t("AI 全自动场景识别", en: "AI Auto Scene Director", ja: "AI 自動シーン認識")
                             : loc.t("当前模板：\(activeManualTemplate?.localizedName ?? "")", en: "Active: \(activeManualTemplate?.localizedName ?? "")", ja: "適用中：\(activeManualTemplate?.localizedName ?? "")")
                        )
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                        if isAuto {
                            Text(loc.t("运行中", en: "AUTO", ja: "自動"))
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(GSTheme.deepInk)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(GSTheme.lakeGradient, in: Capsule())
                        }
                    }

                    Text(isAuto
                         ? loc.t("千类场景实时识别，无静态构图线干扰，后台静默指引落位", en: "Real-time scene AI without distracting grid lines", ja: "ガイド線なしでリアルタイムに最適構図を案内")
                         : (activeManualTemplate?.schoolTitle ?? "")
                    )
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.64))
                    .lineLimit(2)
                }

                Spacer(minLength: 4)

                if !isAuto {
                    Button {
                        camera.selectMaster(nil)
                        dismiss()
                    } label: {
                        Text(loc.t("切回自动", en: "Auto", ja: "自動へ"))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(GSTheme.lakeMist)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(GSTheme.lakePrimary.opacity(0.16), in: Capsule())
                            .overlay(Capsule().stroke(GSTheme.lakeMist.opacity(0.42), lineWidth: 0.7))
                    }
                }
            }

            Divider().background(Color.white.opacity(0.10))

            Toggle(isOn: $settings.syncTemplateParameters) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t("套用模板时同步推荐参数", en: "Sync Recommended Optics & Film", ja: "推奨設定（画角・比率・LUT）を連動"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.94))
                    Text(loc.t("自动切换推荐焦段、画幅、模式与胶片（随时可自由微调）", en: "Applies zoom, aspect, mode & LUT; freely adjustable anytime", ja: "適用後も自由にズームや色味を調整可能"))
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.56))
                }
            }
            .tint(GSTheme.lakePrimary)
        }
        .padding(14)
        .gsLiquidGlassCard(cornerRadius: 18, highlighted: isAuto, tintOpacity: 0.50, shadowRadius: 12)
    }

    // MARK: - 2. 最近常用拍摄模板

    private var recentTemplatesStrip: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(loc.t("最近使用模板", en: "RECENT TEMPLATES", ja: "最近使ったテンプレート"))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(.white.opacity(0.58))
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(recentTemplates) { tpl in
                        let isSelected = activeManualTemplate?.id == tpl.id
                        Button {
                            camera.selectMaster(tpl)
                            dismiss()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tpl.domain.symbolName)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSelected ? GSTheme.deepInk : GSTheme.lakeMist)
                                Text(tpl.localizedName)
                                    .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                                    .foregroundColor(isSelected ? GSTheme.deepInk : .white.opacity(0.90))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7.5)
                            .background {
                                if isSelected {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.065))
                                }
                            }
                            .overlay(
                                Capsule().stroke(
                                    isSelected ? GSTheme.lakeMist.opacity(0.85) : Color.white.opacity(0.13),
                                    lineWidth: 0.7
                                )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - 3. 6 大核心拍摄风格分块大卡片网格

    private var styleBlocksGridSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(loc.t("拍摄风格分块", en: "SHOOTING STYLE BLOCKS", ja: "撮影スタイルカテゴリー"))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.58))
                Spacer()
                Text(loc.t("共 \(MasterPhotographyLibrary.allMasters.count) 套模板", en: "\(MasterPhotographyLibrary.allMasters.count) Templates", ja: "全 \(MasterPhotographyLibrary.allMasters.count) テンプレート"))
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(GSTheme.lakeMist.opacity(0.82))
            }
            .padding(.horizontal, 4)

            LazyVGrid(columns: domainColumns, spacing: 12) {
                ForEach(MasterSubjectDomain.allCases) { domain in
                    let templates = MasterPhotographyLibrary.masters(in: domain)
                    let isDomainActive = activeManualTemplate?.domain == domain

                    NavigationLink {
                        ShootingStyleDomainDetailView(
                            initialDomain: domain,
                            camera: camera,
                            onDismissSheet: { dismiss() }
                        )
                    } label: {
                        StyleBlockTileCard(
                            domain: domain,
                            templateCount: templates.count,
                            isActive: isDomainActive,
                            activeTemplateName: isDomainActive ? activeManualTemplate?.localizedName : nil
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 4. 快捷胶片配方

    private var quickRecipesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(loc.t("快捷胶片配方", en: "QUICK FILM RECIPES", ja: "クイックレシピ"))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.58))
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
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(GSTheme.lakeMist)
                    }
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 8) {
                ForEach(recipes.allRecipes.prefix(4)) { recipe in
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
                                        red: lut?.swatchR ?? 0.6,
                                        green: lut?.swatchG ?? 0.72,
                                        blue: lut?.swatchB ?? 0.86
                                    )
                                )
                                .frame(width: 13, height: 13)
                                .overlay(Circle().stroke(Color.white.opacity(0.50), lineWidth: 0.75))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(recipe.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("\(lut?.localizedName ?? recipe.lutID) · \(recipe.aspectRatio.rawValue)")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(.white.opacity(0.58))
                                    .lineLimit(1)
                            }

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(GSTheme.lakeMist)
                            } else {
                                Text(loc.t("套用", en: "Apply", ja: "適用"))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(GSTheme.lakeMist)
                                    .padding(.horizontal, 9.5)
                                    .padding(.vertical, 4)
                                    .background(GSTheme.lakePrimary.opacity(0.14), in: Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9.5)
                        .gsLiquidGlassCard(cornerRadius: 14, highlighted: isSelected, tintOpacity: 0.42, shadowRadius: 6)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - 第一层：单个拍摄风格分块大卡片（银灰陶瓷玻璃基底 + 8% 克制微光）

private struct StyleBlockTileCard: View {
    let domain: MasterSubjectDomain
    let templateCount: Int
    let isActive: Bool
    let activeTemplateName: String?
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        let rgb = domain.ambientRGB
        let ambient = Color(red: rgb.0, green: rgb.1, blue: rgb.2)

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                        .frame(width: 40, height: 40)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(isActive ? GSTheme.lakeMist.opacity(0.55) : Color.white.opacity(0.14), lineWidth: 0.7)
                        )
                    Image(systemName: domain.symbolName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(isActive ? GSTheme.lakeMist : GSTheme.silverHighlight)
                }

                Spacer()

                if isActive {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(GSTheme.lakeMist)
                            .frame(width: 5, height: 5)
                            .shadow(color: GSTheme.lakeMist.opacity(0.8), radius: 3)
                        Text(loc.t("使用中", en: "ACTIVE", ja: "使用中"))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(GSTheme.lakeMist)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(GSTheme.lakePrimary.opacity(0.16), in: Capsule())
                } else {
                    Text(loc.t("\(templateCount) 套", en: "\(templateCount)", ja: "\(templateCount) 種"))
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.62))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.06), in: Capsule())
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(domain.localizedTitle)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(isActive ? GSTheme.lakeMist : .white.opacity(0.42))
                }

                Text(activeTemplateName ?? domain.localizedSubtitle)
                    .font(.system(size: 10.5, weight: activeTemplateName != nil ? .semibold : .regular))
                    .foregroundColor(activeTemplateName != nil ? GSTheme.lakeMist.opacity(0.92) : .white.opacity(0.56))
                    .lineLimit(1)
            }
        }
        .padding(13)
        .frame(height: 126)
        .background {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.052))

                // 仅右上角极克制微光折射，绝不大面积铺色
                Circle()
                    .fill(ambient.opacity(isActive ? 0.16 : 0.08))
                    .frame(width: 78, height: 78)
                    .blur(radius: 22)
                    .offset(x: 16, y: -18)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isActive
                        ? GSTheme.specularRim(highlighted: true)
                        : GSTheme.specularRim(highlighted: false),
                    lineWidth: isActive ? 1.15 : 0.75
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - 第二层：单分块专属实拍模板指引画廊（支持顶部横滑速切其他分块）

struct ShootingStyleDomainDetailView: View {
    @State private var selectedDomain: MasterSubjectDomain
    @ObservedObject var camera: CameraManager
    @ObservedObject private var loc = LocalizationManager.shared
    let onDismissSheet: () -> Void

    init(initialDomain: MasterSubjectDomain, camera: CameraManager, onDismissSheet: @escaping () -> Void) {
        _selectedDomain = State(initialValue: initialDomain)
        self.camera = camera
        self.onDismissSheet = onDismissSheet
    }

    private var templates: [MasterStyle] {
        MasterPhotographyLibrary.masters(in: selectedDomain)
    }

    var body: some View {
        ZStack {
            GSTheme.sheetBackdrop

            VStack(spacing: 0) {
                // 顶部 6 大分块横向速切胶囊栏
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(MasterSubjectDomain.allCases) { domain in
                            let selected = domain == selectedDomain
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedDomain = domain
                                }
                                AcousticHapticEngine.shared.playDialTick()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: domain.symbolName)
                                        .font(.system(size: 10.5, weight: .semibold))
                                    Text(domain.localizedTitle)
                                        .font(.system(size: 12, weight: selected ? .bold : .medium))
                                }
                                .foregroundColor(selected ? GSTheme.deepInk : .white.opacity(0.76))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background {
                                    if selected {
                                        Capsule().fill(GSTheme.lakeGradient)
                                    } else {
                                        Capsule().fill(Color.white.opacity(0.065))
                                    }
                                }
                                .overlay(
                                    Capsule().stroke(
                                        selected ? GSTheme.lakeMist.opacity(0.85) : Color.white.opacity(0.12),
                                        lineWidth: 0.7
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }

                // 该分块下所有实拍模板指引精装画廊
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        // 分块导语抬头
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(selectedDomain.localizedTitle) · \(loc.t("\(templates.count) 套实拍模板指引", en: "\(templates.count) Shooting Templates", ja: "\(templates.count) テンプレート"))")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(.white.opacity(0.94))
                                Text(selectedDomain.localizedSubtitle)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.56))
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 4)

                        ForEach(templates) { template in
                            let isSelected = camera.masterSelection.manualMaster?.id == template.id
                            ShootingTemplateDetailCard(
                                template: template,
                                isSelected: isSelected,
                                onApply: {
                                    if isSelected {
                                        camera.selectMaster(nil)
                                    } else {
                                        camera.selectMaster(template)
                                        onDismissSheet()
                                    }
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 30)
                }
            }
        }
        .navigationTitle(selectedDomain.localizedTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(loc.t("完成", en: "Done", ja: "完了")) { onDismissSheet() }
                    .foregroundColor(GSTheme.lakeMist)
                    .fontWeight(.semibold)
            }
        }
    }
}

// MARK: - 单个拍摄模板指引精装卡片（示意图 + 定位 + 三步口诀 + 光学参数 + 一键应用）

private struct ShootingTemplateDetailCard: View {
    let template: MasterStyle
    let isSelected: Bool
    let onApply: () -> Void
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 顶部：左侧极简光学示意图 + 右侧名称/气质/光线时机
            HStack(alignment: .top, spacing: 12) {
                TemplateDiagramPreview(kind: template.diagramKind, highlighted: isSelected)
                    .frame(width: 82, height: 64)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        Text(template.localizedName)
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundColor(.white)

                        if isSelected {
                            Text(loc.t("使用中", en: "ACTIVE", ja: "適用中"))
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(GSTheme.deepInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(GSTheme.lakeGradient, in: Capsule())
                        }
                    }

                    Text(template.schoolTitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(GSTheme.lakeMist.opacity(0.90))
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Image(systemName: "sun.max")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.55))
                        Text(template.bestLight)
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            // 三步实拍指引清单（机位 / 光线 / 构图）
            VStack(alignment: .leading, spacing: 7) {
                stepGuideRow(
                    badge: loc.t("机位", en: "POS", ja: "位置"),
                    icon: "camera.viewfinder",
                    text: template.cameraPositionTip
                )
                stepGuideRow(
                    badge: loc.t("光线", en: "LIGHT", ja: "光線"),
                    icon: "sun.max.fill",
                    text: template.lightingTip
                )
                stepGuideRow(
                    badge: loc.t("构图", en: "FRAME", ja: "構図"),
                    icon: "sparkles",
                    text: template.framingTip
                )
            }
            .padding(10)
            .background(Color.white.opacity(0.042), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.6)
            )

            // 底部：推荐光学参数微标签 + 一键应用按钮
            HStack(spacing: 6) {
                paramTag(template.focalBadgeLabel)
                paramTag(template.preferredAspectRatio.rawValue)
                if template.recommendedMode != .photo {
                    paramTag(template.recommendedMode.localizedTitle)
                }
                paramTag(template.recommendedLUTName)

                Spacer(minLength: 4)

                Button(action: onApply) {
                    HStack(spacing: 4) {
                        Image(systemName: isSelected ? "xmark.circle.fill" : "camera.aperture")
                            .font(.system(size: 11, weight: .bold))
                        Text(isSelected
                             ? loc.t("退出模板", en: "Exit", ja: "解除")
                             : loc.t("使用模板", en: "Use", ja: "適用")
                        )
                        .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(isSelected ? GSTheme.lakeMist : GSTheme.deepInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        if isSelected {
                            Capsule().fill(GSTheme.lakePrimary.opacity(0.16))
                        } else {
                            Capsule().fill(GSTheme.lakeGradient)
                        }
                    }
                    .overlay(
                        Capsule().stroke(
                            isSelected ? GSTheme.lakeMist.opacity(0.45) : GSTheme.lakeMist.opacity(0.85),
                            lineWidth: 0.7
                        )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .gsLiquidGlassCard(cornerRadius: 18, highlighted: isSelected, tintOpacity: 0.48, shadowRadius: 10)
    }

    private func stepGuideRow(badge: String, icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .bold))
                Text(badge)
                    .font(.system(size: 9.5, weight: .bold))
            }
            .foregroundColor(GSTheme.lakeMist)
            .frame(width: 44, alignment: .leading)
            .padding(.top, 1.5)

            Text(text)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(.white.opacity(0.84))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func paramTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .foregroundColor(.white.opacity(0.72))
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(Color.white.opacity(0.065), in: Capsule())
    }
}

// MARK: - 34 套模板专属极简光学矢量示意图（仅在模板画廊卡片内展示，帮助一眼读懂取景要点）

private struct TemplateDiagramPreview: View {
    let kind: TemplateDiagramKind
    let highlighted: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let silver = Color.white.opacity(0.42)
            let silverSoft = Color.white.opacity(0.18)
            let ice = highlighted ? GSTheme.lakeMist : GSTheme.lakePrimary

            func dot(_ pt: CGPoint, r: CGFloat = 3.2, color: Color = ice) {
                let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(color))
                let halo = CGRect(x: pt.x - r * 2.1, y: pt.y - r * 2.1, width: r * 4.2, height: r * 4.2)
                ctx.stroke(Path(ellipseIn: halo), with: .color(color.opacity(0.45)), lineWidth: 0.8)
            }

            switch kind {
            case .mountainLayers:
                var back = Path()
                back.move(to: CGPoint(x: 0, y: h * 0.62))
                back.addLine(to: CGPoint(x: w * 0.34, y: h * 0.30))
                back.addLine(to: CGPoint(x: w * 0.56, y: h * 0.52))
                back.addLine(to: CGPoint(x: w * 0.78, y: h * 0.26))
                back.addLine(to: CGPoint(x: w, y: h * 0.56))
                ctx.stroke(back, with: .color(silver), lineWidth: 1.2)
                var fore = Path()
                fore.move(to: CGPoint(x: 0, y: h * 0.86))
                fore.addQuadCurve(to: CGPoint(x: w, y: h * 0.80), control: CGPoint(x: w * 0.48, y: h * 0.68))
                ctx.stroke(fore, with: .color(ice.opacity(0.75)), lineWidth: 1.3)
                dot(CGPoint(x: w * 0.50, y: h * 0.44))

            case .mistyHorizonLow:
                var peaks = Path()
                peaks.move(to: CGPoint(x: 0, y: h * 0.76))
                peaks.addQuadCurve(to: CGPoint(x: w * 0.55, y: h * 0.66), control: CGPoint(x: w * 0.30, y: h * 0.58))
                peaks.addQuadCurve(to: CGPoint(x: w, y: h * 0.78), control: CGPoint(x: w * 0.82, y: h * 0.60))
                ctx.stroke(peaks, with: .color(silver), lineWidth: 1.2)
                var mist = Path()
                mist.move(to: CGPoint(x: w * 0.16, y: h * 0.34))
                mist.addLine(to: CGPoint(x: w * 0.74, y: h * 0.34))
                ctx.stroke(mist, with: .color(silverSoft), style: StrokeStyle(lineWidth: 1.0, dash: [4, 3]))
                dot(CGPoint(x: w * 0.60, y: h * 0.66))

            case .leadingValley:
                var left = Path()
                left.move(to: CGPoint(x: w * 0.08, y: h))
                left.addLine(to: CGPoint(x: w * 0.46, y: h * 0.38))
                var right = Path()
                right.move(to: CGPoint(x: w * 0.92, y: h))
                right.addLine(to: CGPoint(x: w * 0.54, y: h * 0.38))
                ctx.stroke(left, with: .color(silver), lineWidth: 1.2)
                ctx.stroke(right, with: .color(silver), lineWidth: 1.2)
                dot(CGPoint(x: w * 0.50, y: h * 0.36))

            case .centerHorizonSea:
                var horizon = Path()
                horizon.move(to: CGPoint(x: 6, y: h * 0.50))
                horizon.addLine(to: CGPoint(x: w - 6, y: h * 0.50))
                ctx.stroke(horizon, with: .color(ice.opacity(0.85)), lineWidth: 1.3)
                var wave = Path()
                wave.move(to: CGPoint(x: w * 0.25, y: h * 0.70))
                wave.addLine(to: CGPoint(x: w * 0.75, y: h * 0.70))
                ctx.stroke(wave, with: .color(silverSoft), lineWidth: 1.0)
                dot(CGPoint(x: w * 0.50, y: h * 0.50), r: 2.6)

            case .loneWaterSubject:
                var water = Path()
                water.move(to: CGPoint(x: 6, y: h * 0.64))
                water.addLine(to: CGPoint(x: w - 6, y: h * 0.64))
                ctx.stroke(water, with: .color(silverSoft), lineWidth: 1.0)
                dot(CGPoint(x: w * 0.35, y: h * 0.60))

            case .dramaticSunsetSky:
                var ground = Path()
                ground.move(to: CGPoint(x: 0, y: h * 0.78))
                ground.addLine(to: CGPoint(x: w, y: h * 0.78))
                ctx.stroke(ground, with: .color(silver), lineWidth: 1.2)
                let sun = CGRect(x: w * 0.38, y: h * 0.22, width: 18, height: 18)
                ctx.stroke(Path(ellipseIn: sun), with: .color(ice.opacity(0.75)), lineWidth: 1.2)
                dot(CGPoint(x: w * 0.49, y: h * 0.36), r: 2.5)

            case .portraitGazeSpace:
                let head = CGRect(x: w * 0.24, y: h * 0.24, width: 14, height: 14)
                ctx.stroke(Path(ellipseIn: head), with: .color(silver), lineWidth: 1.2)
                var shoulder = Path()
                shoulder.move(to: CGPoint(x: w * 0.16, y: h * 0.80))
                shoulder.addQuadCurve(to: CGPoint(x: w * 0.46, y: h * 0.80), control: CGPoint(x: w * 0.31, y: h * 0.52))
                ctx.stroke(shoulder, with: .color(silver), lineWidth: 1.2)
                var gaze = Path()
                gaze.move(to: CGPoint(x: w * 0.44, y: h * 0.36))
                gaze.addLine(to: CGPoint(x: w * 0.78, y: h * 0.36))
                ctx.stroke(gaze, with: .color(ice.opacity(0.75)), style: StrokeStyle(lineWidth: 1.1, dash: [3, 3]))
                dot(CGPoint(x: w * 0.33, y: h * 0.35), r: 2.5)

            case .portraitSidelight, .portraitBacklitHalo:
                let head = CGRect(x: w * 0.41, y: h * 0.20, width: 15, height: 15)
                ctx.stroke(Path(ellipseIn: head), with: .color(silver), lineWidth: 1.2)
                var body = Path()
                body.move(to: CGPoint(x: w * 0.28, y: h * 0.82))
                body.addQuadCurve(to: CGPoint(x: w * 0.72, y: h * 0.82), control: CGPoint(x: w * 0.50, y: h * 0.48))
                ctx.stroke(body, with: .color(silver), lineWidth: 1.2)
                var ray = Path()
                ray.move(to: CGPoint(x: w * 0.12, y: h * 0.14))
                ray.addLine(to: CGPoint(x: w * 0.36, y: h * 0.32))
                ctx.stroke(ray, with: .color(ice.opacity(0.75)), lineWidth: 1.2)
                dot(CGPoint(x: w * 0.50, y: h * 0.33), r: 2.5)

            case .portraitEnvironment:
                var frame = Path(roundedRect: CGRect(x: 6, y: 12, width: w - 12, height: h - 24), cornerRadius: 4)
                ctx.stroke(frame, with: .color(silverSoft), lineWidth: 1.0)
                var person = Path()
                person.move(to: CGPoint(x: w * 0.34, y: h * 0.44))
                person.addLine(to: CGPoint(x: w * 0.34, y: h * 0.72))
                ctx.stroke(person, with: .color(silver), lineWidth: 1.8)
                dot(CGPoint(x: w * 0.34, y: h * 0.40), r: 2.6)

            case .portraitFullBody:
                var body = Path()
                body.move(to: CGPoint(x: w * 0.50, y: h * 0.40))
                body.addLine(to: CGPoint(x: w * 0.50, y: h * 0.88))
                ctx.stroke(body, with: .color(silver), lineWidth: 1.8)
                var floor = Path()
                floor.move(to: CGPoint(x: w * 0.20, y: h * 0.90))
                floor.addLine(to: CGPoint(x: w * 0.80, y: h * 0.90))
                ctx.stroke(floor, with: .color(ice.opacity(0.65)), lineWidth: 1.0)
                dot(CGPoint(x: w * 0.50, y: h * 0.34), r: 2.8)

            case .portraitDuo:
                dot(CGPoint(x: w * 0.38, y: h * 0.38), r: 2.8)
                dot(CGPoint(x: w * 0.62, y: h * 0.44), r: 2.4, color: silver)
                var arc = Path()
                arc.move(to: CGPoint(x: w * 0.24, y: h * 0.80))
                arc.addQuadCurve(to: CGPoint(x: w * 0.52, y: h * 0.80), control: CGPoint(x: w * 0.38, y: h * 0.54))
                ctx.stroke(arc, with: .color(silver), lineWidth: 1.1)

            case .streetDecisive, .streetSilhouette:
                var street = Path()
                street.move(to: CGPoint(x: 6, y: h * 0.72))
                street.addLine(to: CGPoint(x: w - 6, y: h * 0.72))
                ctx.stroke(street, with: .color(silverSoft), lineWidth: 1.0)
                dot(CGPoint(x: w * 0.62, y: h * 0.56))

            case .streetLightSlash, .stillCoffeeBeam:
                var slash = Path()
                slash.move(to: CGPoint(x: w * 0.14, y: h * 0.08))
                slash.addLine(to: CGPoint(x: w * 0.86, y: h * 0.92))
                ctx.stroke(slash, with: .color(ice.opacity(0.75)), lineWidth: 1.3)
                dot(CGPoint(x: w * 0.38, y: h * 0.60))

            case .streetNeonDepth:
                let leftWall = Path(CGRect(x: 4, y: 6, width: 16, height: h - 12))
                ctx.fill(leftWall, with: .color(Color.white.opacity(0.08)))
                let rightWall = Path(CGRect(x: w - 16, y: 6, width: 12, height: h - 12))
                ctx.fill(rightWall, with: .color(Color.white.opacity(0.08)))
                dot(CGPoint(x: w * 0.58, y: h * 0.48))

            case .streetFramePortal:
                let outer = Path(roundedRect: CGRect(x: 12, y: 10, width: w - 24, height: h - 20), cornerRadius: 5)
                ctx.stroke(outer, with: .color(silver), lineWidth: 1.4)
                dot(CGPoint(x: w * 0.50, y: h * 0.50))

            case .streetMotionTrail:
                for y in [0.42, 0.54, 0.66] as [CGFloat] {
                    var trail = Path()
                    trail.move(to: CGPoint(x: w * 0.12, y: h * y))
                    trail.addLine(to: CGPoint(x: w * 0.74, y: h * y))
                    ctx.stroke(trail, with: .color(silverSoft), style: StrokeStyle(lineWidth: 1.2, dash: [6, 3]))
                }
                dot(CGPoint(x: w * 0.50, y: h * 0.52))

            case .archSymmetry:
                var axis = Path()
                axis.move(to: CGPoint(x: w * 0.50, y: 8))
                axis.addLine(to: CGPoint(x: w * 0.50, y: h - 8))
                ctx.stroke(axis, with: .color(ice.opacity(0.65)), style: StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                let arch = Path(roundedRect: CGRect(x: w * 0.24, y: 14, width: w * 0.52, height: h - 22), cornerRadius: 12)
                ctx.stroke(arch, with: .color(silver), lineWidth: 1.2)
                dot(CGPoint(x: w * 0.50, y: h * 0.50), r: 2.6)

            case .archModernGrid:
                for x in [0.28, 0.50, 0.72] as [CGFloat] {
                    var v = Path()
                    v.move(to: CGPoint(x: w * x, y: 10))
                    v.addLine(to: CGPoint(x: w * x, y: h - 10))
                    ctx.stroke(v, with: .color(silverSoft), lineWidth: 0.9)
                }
                for y in [0.34, 0.66] as [CGFloat] {
                    var hz = Path()
                    hz.move(to: CGPoint(x: 10, y: h * y))
                    hz.addLine(to: CGPoint(x: w - 10, y: h * y))
                    ctx.stroke(hz, with: .color(silverSoft), lineWidth: 0.9)
                }
                dot(CGPoint(x: w * 0.50, y: h * 0.50), r: 2.4)

            case .archLowAngleSky:
                var building = Path()
                building.move(to: CGPoint(x: 6, y: h))
                building.addLine(to: CGPoint(x: w * 0.44, y: h * 0.22))
                building.addLine(to: CGPoint(x: w * 0.64, y: h))
                ctx.stroke(building, with: .color(silver), lineWidth: 1.3)
                dot(CGPoint(x: w * 0.44, y: h * 0.24), r: 2.6)

            case .archWaterReflect:
                var mid = Path()
                mid.move(to: CGPoint(x: 6, y: h * 0.52))
                mid.addLine(to: CGPoint(x: w - 6, y: h * 0.52))
                ctx.stroke(mid, with: .color(ice.opacity(0.75)), lineWidth: 1.1)
                let topBox = Path(CGRect(x: w * 0.30, y: h * 0.18, width: w * 0.40, height: h * 0.32))
                let botBox = Path(CGRect(x: w * 0.30, y: h * 0.54, width: w * 0.40, height: h * 0.28))
                ctx.stroke(topBox, with: .color(silver), lineWidth: 1.1)
                ctx.stroke(botBox, with: .color(silverSoft), lineWidth: 1.0)
                dot(CGPoint(x: w * 0.50, y: h * 0.52), r: 2.3)

            case .archSpiralDepth:
                for r in [22.0, 14.0, 7.0] as [CGFloat] {
                    let c = CGRect(x: w * 0.50 - r, y: h * 0.50 - r, width: r * 2, height: r * 2)
                    ctx.stroke(Path(ellipseIn: c), with: .color(silver.opacity(0.75)), lineWidth: 1.0)
                }
                dot(CGPoint(x: w * 0.50, y: h * 0.50), r: 2.5)

            case .archCityNight:
                let heights: [(CGFloat, CGFloat)] = [(0.16, 0.42), (0.32, 0.28), (0.48, 0.20), (0.64, 0.34), (0.78, 0.46)]
                for (x, topY) in heights {
                    let b = Path(CGRect(x: w * x, y: h * topY, width: 10, height: h * (0.86 - topY)))
                    ctx.stroke(b, with: .color(silver), lineWidth: 1.0)
                }
                dot(CGPoint(x: w * 0.53, y: h * 0.48), r: 2.5)

            case .stillFlatlay:
                let plate = CGRect(x: w * 0.28, y: h * 0.22, width: 26, height: 26)
                ctx.stroke(Path(ellipseIn: plate), with: .color(silver), lineWidth: 1.2)
                let cup = CGRect(x: w * 0.64, y: h * 0.50, width: 14, height: 14)
                ctx.stroke(Path(ellipseIn: cup), with: .color(silverSoft), lineWidth: 1.1)
                dot(CGPoint(x: w * 0.44, y: h * 0.42), r: 2.6)

            case .stillFoodAngle, .stillMinimalObject, .stillBotanical:
                let dish = CGRect(x: w * 0.24, y: h * 0.44, width: w * 0.52, height: 18)
                ctx.stroke(Path(ellipseIn: dish), with: .color(silver), lineWidth: 1.2)
                dot(CGPoint(x: w * 0.50, y: h * 0.50), r: 2.8)

            case .animalEyeLevel, .animalBokehFace:
                var eyeLine = Path()
                eyeLine.move(to: CGPoint(x: 8, y: h * 0.42))
                eyeLine.addLine(to: CGPoint(x: w - 8, y: h * 0.42))
                ctx.stroke(eyeLine, with: .color(silverSoft), style: StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                dot(CGPoint(x: w * 0.50, y: h * 0.42), r: 3.0)

            case .animalBacklitFur, .animalActionBurst, .animalWildSpace:
                var motion = Path()
                motion.move(to: CGPoint(x: w * 0.44, y: h * 0.50))
                motion.addLine(to: CGPoint(x: w * 0.80, y: h * 0.50))
                ctx.stroke(motion, with: .color(ice.opacity(0.65)), style: StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                dot(CGPoint(x: w * 0.36, y: h * 0.50), r: 3.0)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.black.opacity(0.36))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(highlighted ? GSTheme.lakeMist.opacity(0.45) : Color.white.opacity(0.11), lineWidth: 0.7)
        )
    }
}
