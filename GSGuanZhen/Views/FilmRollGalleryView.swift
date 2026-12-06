import Photos
import SwiftUI

/// v7.0 内置「观帧无损胶卷相册」：
/// - 3 列暗房液态玻璃底片墙
/// - 大图双指缩放检视 + 丝滑滑动对比帘（原底片 vs 成片）
/// - 原底片无损重调（重换 48 套 LUT / 强度 / 光学影调 / DepthAnythingV2 大光圈 f 值 / 画幅与水印）
/// - Display P3 广色域 + 完整 EXIF 无损重导出至系统相册
struct FilmRollGalleryView: View {
    @ObservedObject private var store = FilmRollStore.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    var onOpenDarkroomWithImage: (UIImage?) -> Void

    @State private var selectedItem: FilmRollItem? = nil

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                if store.items.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(store.items) { item in
                                FilmRollGridCell(item: item)
                                    .onTapGesture {
                                        selectedItem = item
                                        AcousticHapticEngine.shared.playDialTick()
                                    }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle(loc.t("观帧胶卷相册", en: "GS Film Roll", ja: "観フレームロール"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(loc.t("关闭", en: "Close", ja: "閉じる")) {
                        dismiss()
                    }
                    .foregroundColor(.white.opacity(0.88))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onOpenDarkroomWithImage(nil)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 12, weight: .semibold))
                            Text(loc.t("AI 暗房", en: "Darkroom", ja: "AI 暗室"))
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(GSTheme.lakeMist)
                    }
                }
            }
            .sheet(item: $selectedItem) { item in
                FilmRollDetailView(
                    item: item,
                    onDelete: {
                        store.delete(item)
                        selectedItem = nil
                    },
                    onOpenDarkroom: { img in
                        selectedItem = nil
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            onOpenDarkroomWithImage(img)
                        }
                    }
                )
            }
        }
        .preferredColorScheme(.dark)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "film.stack")
                .font(.system(size: 42, weight: .ultraLight))
                .foregroundStyle(GSTheme.lakeGradient)

            Text(loc.t("胶卷还是空的", en: "Your Film Roll is Empty", ja: "フィルムロールは空です"))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))

            Text(loc.t("拍摄的每一张作品都会自动收录原底片与成片，支持拍后无损重换 48 套 LUT、光圈虚化、画幅与水印，并以 Display P3 完整 EXIF 重导出。", en: "Every shot saves its wide-gamut negative for non-destructive LUT, bokeh, aspect, and watermark re-development with full P3 EXIF export.", ja: "撮影した作品の原版を保存し、撮影後も無劣化で LUT・ボケ・画角を再編集できます。"))
                .font(.system(size: 12.5))
                .foregroundColor(.white.opacity(0.62))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Button {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    onOpenDarkroomWithImage(nil)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                    Text(loc.t("从系统相册导入进入 AI 暗房", en: "Import Photo to AI Darkroom", ja: "写真を取り込んで AI 暗室へ"))
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(GSTheme.deepInk)
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(GSTheme.lakeGradient)
                .clipShape(Capsule())
            }
            .padding(.top, 6)
        }
    }
}

private struct FilmRollGridCell: View {
    let item: FilmRollItem
    @State private var thumb: UIImage? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { geo in
                if let thumb {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                }
            }
            .aspectRatio(3.0 / 4.0, contentMode: .fit)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.62)],
                startPoint: .center,
                endPoint: .bottom
            )

            HStack(spacing: 4) {
                Text("\(item.compositionScore)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(GSTheme.deepInk)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(GSTheme.lakeGradient)
                    .clipShape(Capsule())

                Spacer()

                Text(item.shootingMode)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(1)
            }
            .padding(6)
        }
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.7)
        )
        .onAppear { loadThumb() }
        .onChange(of: item.lutName) { _ in loadThumb() }
        .onChange(of: item.aspectRatioRaw) { _ in loadThumb() }
        .onChange(of: item.watermarkStyleRaw) { _ in loadThumb() }
    }

    private func loadThumb() {
        DispatchQueue.global(qos: .userInitiated).async {
            let loaded = FilmRollStore.shared.image(for: item)
            DispatchQueue.main.async {
                self.thumb = loaded
            }
        }
    }
}

private struct FilmRollDetailView: View {
    let item: FilmRollItem
    var onDelete: () -> Void
    var onOpenDarkroom: (UIImage) -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var settings = AppSettingsStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var renderedImage: UIImage? = nil
    @State private var originalImage: UIImage? = nil
    @State private var isShowingOriginal: Bool = false
    @State private var isSplitCompareActive: Bool = false
    @State private var splitPosition: CGFloat = 0.5
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0

    // v7.0 无损原底片重编辑状态
    @State private var isReDevelopOpen: Bool = false
    @State private var editLUTID: String? = nil
    @State private var editOptics: FilmOpticsSettings = .subtle
    @State private var editRenderingProfile: OpticalRenderingProfile = .organicOptical
    @State private var editAperture: AperturePreset? = nil
    @State private var editAspectRatio: AspectRatioMode = .full
    @State private var editWatermark: WatermarkFrameStyle = .none
    @State private var isRenderingEdit: Bool = false
    @State private var hasUnsavedChanges: Bool = false
    @State private var exportToast: String? = nil
    @State private var renderTask: DispatchWorkItem? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                VStack(spacing: 10) {
                    // 1. 主图像检视区（支持双指缩放、双击 2× 放大、滑动对比帘与按住看原底片）
                    imageViewport
                        .padding(.horizontal, 14)
                        .frame(maxHeight: .infinity)

                    if let exportToast {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(GSTheme.lakeMist)
                            Text(exportToast)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.58)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    // 2. 底部面板：无损重调工作室 OR AI 构图评分与 EXIF 复盘卡片
                    if isReDevelopOpen && originalImage != nil {
                        nonDestructiveStudioPanel
                            .padding(.horizontal, 14)
                            .padding(.bottom, 10)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        metadataAndActionsPanel
                    }
                }
                .padding(.top, 6)
            }
            .navigationTitle(item.shootingMode)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(loc.t("返回", en: "Back", ja: "戻る")) { dismiss() }
                        .foregroundColor(.white.opacity(0.88))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        if originalImage != nil {
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    isSplitCompareActive.toggle()
                                    if isSplitCompareActive {
                                        zoomScale = 1.0
                                        lastZoomScale = 1.0
                                    }
                                }
                                AcousticHapticEngine.shared.playDialTick()
                            } label: {
                                Image(systemName: isSplitCompareActive ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
                                    .foregroundColor(isSplitCompareActive ? GSTheme.lakeMist : .white.opacity(0.84))
                            }
                        }

                        if let img = renderedImage {
                            ShareLink(
                                item: Image(uiImage: img),
                                preview: SharePreview(loc.brandName, image: Image(uiImage: img))
                            ) {
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundColor(GSTheme.lakeMist)
                            }
                        }

                        Button(role: .destructive) {
                            onDelete()
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red.opacity(0.85))
                        }
                    }
                }
            }
            .onAppear {
                editLUTID = item.lutID
                editOptics = item.resolvedOptics
                editRenderingProfile = item.resolvedRenderingProfile
                editAperture = item.resolvedAperturePreset
                editAspectRatio = AspectRatioMode(rawValue: item.aspectRatioRaw) ?? .full
                editWatermark = item.resolvedWatermarkStyle

                DispatchQueue.global(qos: .userInitiated).async {
                    let r = FilmRollStore.shared.image(for: item)
                    let o = FilmRollStore.shared.originalImage(for: item)
                    DispatchQueue.main.async {
                        self.renderedImage = r
                        self.originalImage = o
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - 图像检视区（支持双指缩放 + 滑动对比帘 + 渲染进度）

    private var imageViewport: some View {
        ZStack {
            if let graded = renderedImage {
                if isSplitCompareActive, let orig = originalImage {
                    GeometryReader { geo in
                        ZStack {
                            Image(uiImage: graded)
                                .resizable()
                                .scaledToFit()
                                .frame(width: geo.size.width, height: geo.size.height)

                            Image(uiImage: orig)
                                .resizable()
                                .scaledToFit()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .mask(
                                    HStack(spacing: 0) {
                                        Rectangle()
                                            .frame(width: max(0, geo.size.width * splitPosition))
                                        Spacer(minLength: 0)
                                    }
                                )

                            // 冰川湖蓝滑动分割线与拖拽手柄
                            Rectangle()
                                .fill(GSTheme.lakeMist.opacity(0.92))
                                .frame(width: 1.5, height: geo.size.height)
                                .position(x: geo.size.width * splitPosition, y: geo.size.height / 2)
                                .shadow(color: GSTheme.lakePrimary.opacity(0.8), radius: 5)

                            ZStack {
                                Circle()
                                    .fill(GSTheme.lakeGradient)
                                    .frame(width: 28, height: 28)
                                Image(systemName: "arrow.left.and.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(GSTheme.deepInk)
                            }
                            .position(x: geo.size.width * splitPosition, y: geo.size.height / 2)
                            .shadow(color: Color.black.opacity(0.45), radius: 6)

                            // 左右标签
                            VStack {
                                HStack {
                                    badgePill(loc.t("原始底片", en: "ORIGINAL", ja: "原版"), highlighted: false)
                                    Spacer()
                                    badgePill(loc.t("成片", en: "GRADED", ja: "仕上"), highlighted: true)
                                }
                                .padding(10)
                                Spacer()
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let ratio = value.location.x / max(1, geo.size.width)
                                    splitPosition = min(0.95, max(0.05, ratio))
                                }
                        )
                    }
                } else {
                    ZStack(alignment: .topTrailing) {
                        let active = isShowingOriginal ? (originalImage ?? graded) : graded
                        Image(uiImage: active)
                            .resizable()
                            .scaledToFit()
                            .scaleEffect(zoomScale)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(GSTheme.specularRim(highlighted: isShowingOriginal), lineWidth: 0.9)
                            )
                            .shadow(color: Color.black.opacity(0.5), radius: 18, y: 8)
                            .gesture(
                                MagnificationGesture()
                                    .onChanged { val in
                                        zoomScale = min(4.0, max(1.0, lastZoomScale * val))
                                    }
                                    .onEnded { _ in
                                        if zoomScale < 1.06 {
                                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                                zoomScale = 1.0
                                            }
                                        }
                                        lastZoomScale = zoomScale
                                    }
                            )
                            .onTapGesture(count: 2) {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    if zoomScale > 1.2 {
                                        zoomScale = 1.0
                                        lastZoomScale = 1.0
                                    } else {
                                        zoomScale = 2.4
                                        lastZoomScale = 2.4
                                    }
                                }
                                AcousticHapticEngine.shared.playDialTick()
                            }
                            .onLongPressGesture(minimumDuration: 0.22, pressing: { pressing in
                                if originalImage != nil {
                                    isShowingOriginal = pressing
                                    if pressing { AcousticHapticEngine.shared.playDialTick() }
                                }
                            }, perform: {})

                        if originalImage != nil {
                            badgePill(
                                isShowingOriginal
                                    ? loc.t("原始底片", en: "ORIGINAL", ja: "原版")
                                    : loc.t("长按看原图 · 双指放大", en: "Hold Original · Pinch Zoom", ja: "長押し比較・ピンチ拡大"),
                                highlighted: isShowingOriginal
                            )
                            .padding(10)
                        }
                    }
                }
            } else {
                ProgressView()
                    .tint(GSTheme.lakeMist)
            }

            if isRenderingEdit {
                HStack(spacing: 7) {
                    ProgressView()
                        .tint(GSTheme.lakeMist)
                        .scaleEffect(0.8)
                    Text(loc.t("Display P3 无损重渲染中...", en: "Rendering P3...", ja: "P3 再現像中..."))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .gsLiquidGlassCapsule(highlighted: true, tintOpacity: 0.65)
            }
        }
    }

    private func badgePill(_ text: String, highlighted: Bool) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .bold))
            .foregroundColor(highlighted ? GSTheme.deepInk : .white.opacity(0.92))
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background {
                if highlighted {
                    Capsule().fill(GSTheme.lakeGradient)
                } else {
                    Capsule().fill(Color.black.opacity(0.55))
                }
            }
            .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.6))
    }

    // MARK: - 常规信息卡片与操作入口

    private var metadataAndActionsPanel: some View {
        VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.14), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: CGFloat(max(0, min(100, item.compositionScore))) / 100.0)
                            .stroke(GSTheme.lakeGradient, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: -2) {
                            Text("\(item.compositionScore)")
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("AI")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(GSTheme.lakeMist)
                        }
                    }
                    .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(item.masterName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            Text(activeEditLUTDisplayName)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(GSTheme.lakeMist)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(GSTheme.lakePrimary.opacity(0.2))
                                .clipShape(Capsule())
                        }
                        Text("\(item.focalLengthMM)mm · \(editAperture?.rawValue ?? item.aperture) · \(item.shutterSpeed) · ISO \(item.iso)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.72))
                    }
                    Spacer()
                }

                if !item.masterCritique.isEmpty {
                    Text(item.masterCritique)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.84))
                        .lineLimit(2)
                }
            }
            .padding(13)
            .gsLiquidGlassCard(cornerRadius: 16, highlighted: false, tintOpacity: 0.48)
            .padding(.horizontal, 14)

            HStack(spacing: 10) {
                if originalImage != nil {
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                            isReDevelopOpen = true
                        }
                        AcousticHapticEngine.shared.playDialTick()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                            Text(loc.t("无损重调底片", en: "Re-Develop", ja: "無劣化再現像"))
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(GSTheme.deepInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(GSTheme.lakeGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }

                if let img = originalImage ?? renderedImage {
                    Button {
                        onOpenDarkroom(img)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "wand.and.stars")
                            Text(loc.t("AI 暗房超分", en: "AI Darkroom", ja: "AI 暗室"))
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(GSTheme.lakeMist)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .gsLiquidGlassCard(cornerRadius: 14, highlighted: true, tintOpacity: 0.46)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }

    // MARK: - v7.0 原底片无损重编辑面板（48 LUT / 强度 / 光学影调 / 大光圈 f 值 / 画幅 / 水印 + Display P3 EXIF 重导出）

    private var nonDestructiveStudioPanel: some View {
        VStack(spacing: 10) {
            // 顶部标题与完成/导出按钮
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "camera.filters")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                    Text(loc.t("原底片无损重调 (Display P3)", en: "Non-Destructive Studio (P3)", ja: "無劣化再現像 (P3)"))
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        isReDevelopOpen = false
                    }
                } label: {
                    Text(loc.t("收起", en: "Done", ja: "閉じる"))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.76))
                }
            }

            // 1. 48 套 3D LUT 滑动选择
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    studioChip(title: loc.t("原片", en: "Natural", ja: "原色"), selected: editLUTID == nil) {
                        editLUTID = nil
                        scheduleNonDestructiveRender()
                    }
                    ForEach(FilmLUTLibrary.allLUTs) { lut in
                        studioChip(
                            title: lut.localizedName,
                            selected: editLUTID == lut.id,
                            dotColor: Color(red: lut.swatchR, green: lut.swatchG, blue: lut.swatchB)
                        ) {
                            editLUTID = lut.id
                            scheduleNonDestructiveRender()
                        }
                    }
                }
            }

            // 2. 胶片强度滑杆（选中 LUT 时生效）
            if editLUTID != nil {
                HStack(spacing: 8) {
                    Text(loc.t("强度", en: "Mix", ja: "強度"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.74))
                        .frame(width: 30, alignment: .leading)
                    Slider(value: $editOptics.lutIntensity, in: 0.0...1.0, step: 0.05) { editing in
                        if !editing { scheduleNonDestructiveRender() }
                    }
                    .tint(GSTheme.lakePrimary)
                    Text("\(Int((editOptics.lutIntensity * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(GSTheme.lakeMist)
                        .frame(width: 34, alignment: .trailing)
                }
            }

            // 3. 光学影调档位 + 景深大光圈重调（DepthAnythingV2）
            HStack(spacing: 6) {
                ForEach(OpticalRenderingProfile.allCases) { prof in
                    studioChip(title: prof.localizedName, selected: editRenderingProfile == prof) {
                        editRenderingProfile = prof
                        scheduleNonDestructiveRender()
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    studioChip(title: loc.t("原景深", en: "No Bokeh", ja: "ボケなし"), selected: editAperture == nil) {
                        editAperture = nil
                        scheduleNonDestructiveRender()
                    }
                    ForEach(AperturePreset.allCases) { ap in
                        studioChip(title: ap.rawValue, selected: editAperture == ap) {
                            editAperture = ap
                            scheduleNonDestructiveRender()
                        }
                    }

                    Divider().frame(height: 14).background(Color.white.opacity(0.2))

                    ForEach(AspectRatioMode.allCases) { ratio in
                        studioChip(title: ratio.rawValue, selected: editAspectRatio == ratio) {
                            editAspectRatio = ratio
                            scheduleNonDestructiveRender()
                        }
                    }

                    Divider().frame(height: 14).background(Color.white.opacity(0.2))

                    ForEach(WatermarkFrameStyle.allCases) { wm in
                        studioChip(title: wm.localizedName, selected: editWatermark == wm) {
                            editWatermark = wm
                            scheduleNonDestructiveRender()
                        }
                    }
                }
            }

            // 4. 保存到胶卷 + Display P3 完整 EXIF 重导出至系统相册
            HStack(spacing: 8) {
                Button {
                    saveChangesToRollAndExport(exportToPhotos: false)
                } label: {
                    Text(loc.t("更新胶卷", en: "Save to Roll", ja: "ロール更新"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(GSTheme.lakeMist)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .gsLiquidGlassCard(cornerRadius: 12, highlighted: hasUnsavedChanges, tintOpacity: 0.45)
                }

                Button {
                    saveChangesToRollAndExport(exportToPhotos: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.down")
                        Text(loc.t("导出 P3 成片到相册", en: "Export P3 to Photos", ja: "P3 写真へ保存"))
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(GSTheme.deepInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(GSTheme.lakeGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(12)
        .gsLiquidGlassCard(cornerRadius: 18, highlighted: true, tintOpacity: 0.56)
    }

    private func studioChip(
        title: String,
        selected: Bool,
        dotColor: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
            AcousticHapticEngine.shared.playDialTick()
        } label: {
            HStack(spacing: 4) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6.5, height: 6.5)
                }
                Text(title)
                    .font(.system(size: 10.5, weight: selected ? .bold : .medium))
            }
            .foregroundColor(selected ? GSTheme.deepInk : .white.opacity(0.84))
            .padding(.horizontal, 9.5)
            .padding(.vertical, 5)
            .background(selected ? AnyShapeStyle(GSTheme.lakeGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
            .clipShape(Capsule())
        }
    }

    private var activeEditLUTDisplayName: String {
        if let id = editLUTID, let lut = FilmLUTLibrary.lut(by: id) {
            return lut.localizedName
        }
        return editLUTID == nil ? loc.t("原片自然", en: "Natural", ja: "原色") : item.lutName
    }

    private func scheduleNonDestructiveRender() {
        renderTask?.cancel()
        hasUnsavedChanges = true
        guard let baseOriginal = originalImage else { return }

        let chosenLUT = editLUTID
        let chosenOptics = editOptics
        let chosenProfile = editRenderingProfile
        let chosenAperture = editAperture
        let chosenRatio = editAspectRatio
        let chosenWatermark = editWatermark
        let skinProtect = settings.isSkinToneProtectionEnabled
        let meta = CapturedPhotoMetadata(
            deviceName: item.deviceName,
            focalLengthMM: item.focalLengthMM,
            aperture: chosenAperture?.rawValue ?? item.aperture,
            shutterSpeed: item.shutterSpeed,
            iso: item.iso,
            masterName: item.masterName,
            lutName: activeEditLUTDisplayName,
            compositionScore: item.compositionScore,
            masterCritique: item.masterCritique,
            aspectRatio: chosenRatio,
            timestamp: item.createdAt
        )

        isRenderingEdit = true
        let work = DispatchWorkItem {
            var working = baseOriginal
            if let ap = chosenAperture {
                working = ApertureBokehEngine.applyOpticalBokeh(to: working, aperture: ap)
            }
            let graded = MasterToneProcessor.processCapturedImage(
                working,
                lutID: chosenLUT,
                fallbackPreset: .natural,
                optics: chosenOptics,
                aspectRatio: chosenRatio,
                isColorEnabled: chosenLUT != nil,
                renderingProfile: chosenProfile,
                skinToneProtection: skinProtect,
                shadowDenoiseISO: item.iso
            )
            let finalOut = WatermarkRenderer.render(
                image: graded,
                style: chosenWatermark,
                metadata: meta
            )
            DispatchQueue.main.async {
                self.renderedImage = finalOut
                self.isRenderingEdit = false
            }
        }
        renderTask = work
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.14, execute: work)
    }

    private func saveChangesToRollAndExport(exportToPhotos: Bool) {
        guard let finalImg = renderedImage else { return }
        let lutDisplay = activeEditLUTDisplayName
        let format = settings.captureFormat

        FilmRollStore.shared.updateNonDestructiveRender(
            for: item.id,
            rendered: finalImg,
            lutID: editLUTID,
            lutName: lutDisplay,
            optics: editOptics,
            renderingProfile: editRenderingProfile,
            aperturePreset: editAperture,
            aspectRatio: editAspectRatio,
            watermarkStyle: editWatermark
        ) { _ in
            self.hasUnsavedChanges = false
        }

        if exportToPhotos {
            DispatchQueue.global(qos: .userInitiated).async {
                let sourceEXIF = FilmRollStore.shared.originalData(for: item)
                guard let encoded = MasterToneProcessor.encodePhotoData(
                    image: finalImg,
                    format: format,
                    sourceEXIFData: sourceEXIF,
                    quality: 0.95
                ) else { return }

                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    guard status == .authorized || status == .limited else { return }
                    PHPhotoLibrary.shared().performChanges({
                        let req = PHAssetCreationRequest.forAsset()
                        req.addResource(with: .photo, data: encoded, options: nil)
                    }) { success, _ in
                        DispatchQueue.main.async {
                            if success {
                                AcousticHapticEngine.shared.playOptimalCue()
                                showToast(loc.t("已导出 Display P3 完整 EXIF 成片", en: "Exported P3 Photo with EXIF", ja: "P3・EXIF 付きで保存完了"))
                            }
                        }
                    }
                }
            }
        } else {
            AcousticHapticEngine.shared.playOptimalCue()
            showToast(loc.t("胶卷成片已无损更新", en: "Film Roll Updated", ja: "ロールを更新しました"))
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            exportToast = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation(.easeInOut(duration: 0.2)) {
                if exportToast == text { exportToast = nil }
            }
        }
    }
}
