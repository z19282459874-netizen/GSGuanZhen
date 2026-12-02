import SwiftUI

/// 内置「观帧胶卷相册」：
/// 3 列暗房液态玻璃底片墙 + 大图全屏检视 + 按住对比无滤镜原图 + 完整 EXIF/AI 构图复盘卡片 + 一键进入 AI 暗房精修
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

            Text(loc.t("拍摄的每一张作品都会自动收录于此，支持按住原图对比、查看 EXIF 与 AI 构图复盘。", en: "Every captured frame appears here with press-to-compare original, EXIF, and AI composition review.", ja: "撮影した作品はここに保存され、元画像比較やEXIF確認ができます。"))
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

            // 底部柔和渐变与 AI 评分角标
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
        .onAppear {
            if thumb == nil {
                DispatchQueue.global(qos: .userInitiated).async {
                    let loaded = FilmRollStore.shared.image(for: item)
                    DispatchQueue.main.async {
                        self.thumb = loaded
                    }
                }
            }
        }
    }
}

private struct FilmRollDetailView: View {
    let item: FilmRollItem
    var onDelete: () -> Void
    var onOpenDarkroom: (UIImage) -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var renderedImage: UIImage? = nil
    @State private var originalImage: UIImage? = nil
    @State private var isShowingOriginal: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                VStack(spacing: 12) {
                    ZStack(alignment: .topTrailing) {
                        if let active = (isShowingOriginal ? (originalImage ?? renderedImage) : renderedImage) {
                            Image(uiImage: active)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(GSTheme.specularRim(highlighted: isShowingOriginal), lineWidth: 0.9)
                                )
                                .shadow(color: Color.black.opacity(0.5), radius: 18, y: 8)
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { _ in
                                            if originalImage != nil && !isShowingOriginal {
                                                isShowingOriginal = true
                                                AcousticHapticEngine.shared.playDialTick()
                                            }
                                        }
                                        .onEnded { _ in
                                            isShowingOriginal = false
                                        }
                                )
                        } else {
                            ProgressView()
                                .tint(GSTheme.lakeMist)
                        }

                        if originalImage != nil {
                            Text(
                                isShowingOriginal
                                    ? loc.t("原始底片", en: "ORIGINAL", ja: "元画像")
                                    : loc.t("按住对比原图", en: "Hold to Compare", ja: "長押しで比較")
                            )
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(isShowingOriginal ? GSTheme.deepInk : .white.opacity(0.92))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background {
                                if isShowingOriginal {
                                    Capsule().fill(GSTheme.lakeGradient)
                                } else {
                                    Capsule().fill(Color.black.opacity(0.55))
                                }
                            }
                            .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.6))
                            .padding(10)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(maxHeight: .infinity)

                    // AI 构图评分与 EXIF 液态玻璃卡片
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
                                    Text(item.lutName)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(GSTheme.lakeMist)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(GSTheme.lakePrimary.opacity(0.2))
                                        .clipShape(Capsule())
                                }
                                Text("\(item.focalLengthMM)mm · \(item.aperture) · \(item.shutterSpeed) · ISO \(item.iso)")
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
                    .padding(.horizontal, 16)

                    if let img = originalImage ?? renderedImage {
                        Button {
                            onOpenDarkroom(img)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "wand.and.stars")
                                Text(loc.t("进入 AI 暗房二次精修与换相框", en: "Edit in AI Darkroom", ja: "AI 暗室で再編集"))
                            }
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(GSTheme.deepInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12.5)
                            .background(GSTheme.lakeGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                    }
                }
                .padding(.top, 8)
            }
            .navigationTitle(item.shootingMode)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(loc.t("返回", en: "Back", ja: "戻る")) { dismiss() }
                        .foregroundColor(.white.opacity(0.88))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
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
}
