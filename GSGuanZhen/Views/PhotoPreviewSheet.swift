import SwiftUI

/// 拍摄完成后的 AI 构图复盘与暗房直通卡片页（清透浅湖蓝液态玻璃版）
struct PhotoPreviewSheet: View {
    let image: UIImage
    let metadata: CapturedPhotoMetadata?
    var onOpenDarkroom: (() -> Void)? = nil

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                VStack(spacing: 14) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(GSTheme.specularRim(highlighted: false), lineWidth: 0.85)
                        )
                        .shadow(color: Color.black.opacity(0.48), radius: 18, y: 8)
                        .padding(.horizontal, 16)
                        .frame(maxHeight: .infinity)

                    if let meta = metadata {
                        reviewCard(meta)
                            .padding(.horizontal, 16)
                    }

                    if let onOpenDarkroom {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                onOpenDarkroom()
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 14, weight: .bold))
                                Text(loc.t("进入 AI 暗房二次精修与换相框", en: "Open in AI Darkroom", ja: "AI 暗室で再編集"))
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundColor(GSTheme.deepInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(GSTheme.lakeGradient)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Color.white.opacity(0.45), lineWidth: 0.8)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: GSTheme.lakePrimary.opacity(0.36), radius: 12, y: 4)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                    }
                }
                .padding(.top, 8)
            }
            .navigationTitle(loc.t("拍后 AI 复盘", en: "AI Review", ja: "AI レビュー"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(loc.t("关闭", en: "Close", ja: "閉じる")) {
                        dismiss()
                    }
                    .foregroundColor(.white.opacity(0.88))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    ShareLink(
                        item: Image(uiImage: image),
                        preview: SharePreview(loc.brandName, image: Image(uiImage: image))
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(GSTheme.lakeMist)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func reviewCard(_ meta: CapturedPhotoMetadata) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.14), lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(100, meta.compositionScore))) / 100.0)
                        .stroke(GSTheme.lakeGradient, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .shadow(color: GSTheme.lakeMist.opacity(0.6), radius: 4)
                    VStack(spacing: -2) {
                        Text("\(meta.compositionScore)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text("AI")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(GSTheme.lakeMist)
                    }
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(meta.masterName)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(.white)
                        Text(meta.lutName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(GSTheme.lakeMist)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(GSTheme.lakePrimary.opacity(0.18))
                            .overlay(Capsule().stroke(GSTheme.lakeMist.opacity(0.35), lineWidth: 0.6))
                            .clipShape(Capsule())
                    }
                    Text("\(meta.deviceName)  ·  \(meta.exifSummary)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.66))
                }
                Spacer()
            }

            if !meta.masterCritique.isEmpty {
                Text("「\(meta.masterCritique)」")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .gsLiquidGlassCard(cornerRadius: 18, highlighted: true, tintOpacity: 0.52, shadowRadius: 12)
    }
}
