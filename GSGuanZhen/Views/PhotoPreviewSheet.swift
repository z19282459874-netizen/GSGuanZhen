import SwiftUI

/// 拍摄完成后的 AI 构图复盘与暗房直通卡片页
struct PhotoPreviewSheet: View {
    let image: UIImage
    let metadata: CapturedPhotoMetadata?
    var onOpenDarkroom: (() -> Void)? = nil

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    private let iceBlue = Color(red: 0.44, green: 0.84, blue: 1.00)
    private let deepInk = Color(red: 0.04, green: 0.10, blue: 0.18)

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.05, blue: 0.08).ignoresSafeArea()

                VStack(spacing: 14) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: .black.opacity(0.45), radius: 16, y: 6)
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
                            HStack(spacing: 6) {
                                Image(systemName: "wand.and.stars")
                                Text(loc.t("进入 AI 暗房二次精修与换相框", en: "Open in AI Darkroom", ja: "AI 暗室で再編集"))
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundColor(deepInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(iceBlue)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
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
                    .foregroundColor(.white)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    ShareLink(
                        item: Image(uiImage: image),
                        preview: SharePreview(loc.brandName, image: Image(uiImage: image))
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(iceBlue)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func reviewCard(_ meta: CapturedPhotoMetadata) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                // 构图评分环
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.14), lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(100, meta.compositionScore))) / 100.0)
                        .stroke(iceBlue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: -2) {
                        Text("\(meta.compositionScore)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text("AI")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(iceBlue)
                    }
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(meta.masterName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Text(meta.lutName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(iceBlue)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(iceBlue.opacity(0.16))
                            .clipShape(Capsule())
                    }
                    Text("\(meta.deviceName)  ·  \(meta.exifSummary)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.68))
                }
                Spacer()
            }

            if !meta.masterCritique.isEmpty {
                Text("「\(meta.masterCritique)」")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(iceBlue.opacity(0.28), lineWidth: 0.8))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
