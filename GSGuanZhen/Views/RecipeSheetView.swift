import PhotosUI
import SwiftUI
import UIKit

/// 摄影师「配方 Recipe」生态抽屉：内置经典胶片配方 + 自定义保存 + 瑞士二维码卡片分享 + 离线扫码/短码导入
struct RecipeSheetView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var recipeManager = RecipeManager.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var newRecipeName: String = ""
    @State private var importCodeText: String = ""
    @State private var showImportAlert = false
    @State private var selectedQRPhotoItem: PhotosPickerItem? = nil
    @State private var previewCardRecipe: PhotographyRecipe? = nil
    @State private var statusBanner: String? = nil

    private let iceBlue = Color(red: 0.44, green: 0.82, blue: 1.00)
    private let deepInk = Color(red: 0.04, green: 0.10, blue: 0.18)

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.06, blue: 0.10).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let banner = statusBanner {
                            Text(banner)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(deepInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(iceBlue)
                                .clipShape(Capsule())
                        }

                        // 1. 将当前相机参数保存为我的专属配方
                        saveCurrentCard

                        // 2. 离线导入他人配方（相册选二维码卡片 或 粘贴 GSFRAME:// 短码）
                        importSection

                        // 3. 配方列表
                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("精选与我的摄影配方", en: "Curated & Saved Recipes", ja: "厳選・マイレシピ"))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white.opacity(0.65))
                                .padding(.horizontal, 4)

                            ForEach(recipeManager.allRecipes) { recipe in
                                recipeRow(recipe)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(loc.t("摄影配方 Recipe", en: "Film Recipes", ja: "フィルムレシピ"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("完成", en: "Done", ja: "完了")) { dismiss() }
                        .foregroundColor(iceBlue)
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $previewCardRecipe) { recipe in
                RecipeCardShareSheet(recipe: recipe)
            }
            .onChange(of: selectedQRPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data),
                       let decoded = recipeManager.decodeRecipe(from: img) {
                        await MainActor.run {
                            recipeManager.saveRecipe(decoded)
                            camera.applyRecipe(decoded)
                            showBanner(loc.t("二维码导入成功：\(decoded.name)", en: "Imported: \(decoded.name)", ja: "読込成功：\(decoded.name)"))
                        }
                    } else {
                        await MainActor.run {
                            showBanner(loc.t("未识别到 GS Frame 配方二维码", en: "No GS Frame QR found", ja: "QRコードが見つかりません"))
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var saveCurrentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.t("保存当前拍摄参数为新配方", en: "Save Current Setup as Recipe", ja: "現在の設定をレシピ保存"))
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(.white)

            HStack(spacing: 8) {
                TextField(loc.t("输入配方名称（如：冰岛蓝调）", en: "Recipe name...", ja: "レシピ名を入力..."), text: $newRecipeName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    let clean = newRecipeName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let name = clean.isEmpty ? "\(camera.activeLUTDisplayName) Custom" : clean
                    let lutID = camera.selectedLUTID
                        ?? FilmLUTLibrary.lutID(for: camera.feedback.activeMaster.tonePreset)
                        ?? "glacier_swiss_blue"
                    let recipe = PhotographyRecipe(
                        id: "usr_\(UUID().uuidString.prefix(8))",
                        name: name,
                        author: DeviceCapabilityManager.shared.marketingName,
                        lutID: lutID,
                        masterID: camera.masterSelection.manualMaster?.id,
                        aspectRatio: camera.aspectRatioMode,
                        watermarkStyle: camera.watermarkStyle,
                        optics: camera.filmOptics,
                        isBuiltIn: false
                    )
                    recipeManager.saveRecipe(recipe)
                    newRecipeName = ""
                    showBanner(loc.t("已保存配方：\(name)", en: "Saved: \(name)", ja: "保存完了：\(name)"))
                } label: {
                    Text(loc.t("保存", en: "Save", ja: "保存"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(deepInk)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(iceBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }

            Text("\(camera.activeLUTDisplayName) · \(camera.aspectRatioMode.rawValue) · \(loc.t("颗粒", en: "Grain", ja: "粒子")) \(Int(camera.filmOptics.grainAmount * 100))% · \(camera.watermarkStyle.localizedName)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.white.opacity(0.58))
        }
        .padding(14)
        .background(Color.white.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(iceBlue.opacity(0.28), lineWidth: 0.8))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var importSection: some View {
        HStack(spacing: 10) {
            PhotosPicker(selection: $selectedQRPhotoItem, matching: .images) {
                HStack(spacing: 6) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 14, weight: .semibold))
                    Text(loc.t("相册扫配方卡", en: "Scan QR Photo", ja: "QR画像から読込"))
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(iceBlue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(iceBlue.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(iceBlue.opacity(0.45), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            Button {
                if let clip = UIPasteboard.general.string, let imported = recipeManager.importFromCode(clip) {
                    camera.applyRecipe(imported)
                    showBanner(loc.t("已从剪贴板导入：\(imported.name)", en: "Imported from clipboard", ja: "クリップボードから読込"))
                } else {
                    showImportAlert = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(loc.t("粘贴短码导入", en: "Paste Code", ja: "コード貼付"))
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.9))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.16), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
        }
        .alert(loc.t("粘贴 GSFRAME:// 配方短码", en: "Paste GSFRAME:// Code", ja: "GSFRAME:// コード入力"), isPresented: $showImportAlert) {
            TextField("GSFRAME://R1/...", text: $importCodeText)
            Button(loc.t("导入", en: "Import", ja: "読込")) {
                if let imported = recipeManager.importFromCode(importCodeText) {
                    camera.applyRecipe(imported)
                    showBanner(loc.t("已导入：\(imported.name)", en: "Imported: \(imported.name)", ja: "読込完了：\(imported.name)"))
                } else {
                    showBanner(loc.t("配方短码格式无效", en: "Invalid recipe code", ja: "無効なコードです"))
                }
                importCodeText = ""
            }
            Button(loc.t("取消", en: "Cancel", ja: "キャンセル"), role: .cancel) {}
        }
    }

    private func recipeRow(_ recipe: PhotographyRecipe) -> some View {
        let lut = FilmLUTLibrary.lut(by: recipe.lutID)
        let swatch = lut.map { Color(red: $0.swatchR, green: $0.swatchG, blue: $0.swatchB) } ?? iceBlue

        return HStack(spacing: 12) {
            Button {
                camera.applyRecipe(recipe)
                dismiss()
            } label: {
                HStack(spacing: 11) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(swatch)
                        .frame(width: 38, height: 38)
                        .overlay(
                            Text(recipe.aspectRatio.rawValue)
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .shadow(radius: 2)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(recipe.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            if recipe.isBuiltIn {
                                Text("PRO")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundColor(deepInk)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(iceBlue)
                                    .clipShape(Capsule())
                            }
                        }
                        Text("\(lut?.localizedName ?? recipe.lutID) · \(recipe.watermarkStyle.localizedName)")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                    Spacer()
                }
            }

            Button {
                previewCardRecipe = recipe
            } label: {
                Image(systemName: "qrcode")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(iceBlue)
                    .frame(width: 36, height: 36)
                    .background(iceBlue.opacity(0.14))
                    .clipShape(Circle())
            }

            if !recipe.isBuiltIn {
                Button {
                    recipeManager.deleteRecipe(id: recipe.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.45))
                        .frame(width: 30, height: 30)
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.10), lineWidth: 0.8))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func showBanner(_ msg: String) {
        withAnimation { statusBanner = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if statusBanner == msg {
                withAnimation { statusBanner = nil }
            }
        }
    }
}

/// 配方二维码卡片高清预览 & 一键分享/复制短码弹窗
private struct RecipeCardShareSheet: View {
    let recipe: PhotographyRecipe
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private let iceBlue = Color(red: 0.44, green: 0.82, blue: 1.00)

    var body: some View {
        let cardImage = RecipeManager.shared.renderRecipeCard(for: recipe)
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.07, blue: 0.11).ignoresSafeArea()
                VStack(spacing: 16) {
                    Image(uiImage: cardImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                        .padding(.horizontal, 24)

                    HStack(spacing: 12) {
                        Button {
                            UIPasteboard.general.string = recipe.shareCode
                            copied = true
                        } label: {
                            Label(copied ? "已复制短码" : "复制分享短码", systemImage: copied ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        ShareLink(
                            item: Image(uiImage: cardImage),
                            preview: SharePreview(recipe.name, image: Image(uiImage: cardImage))
                        ) {
                            Label("分享配方卡片", systemImage: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(iceBlue)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 16)
            }
            .navigationTitle(recipe.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }.foregroundColor(iceBlue)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
