import SwiftUI

/// 世界各国摄影大师构图与影调灵感库（支持 8 大全题材筛选、一键载入取景实战）
struct MasterLibrarySheet: View {
    @ObservedObject var camera: CameraManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDomain: MasterSubjectDomain? = nil
    @State private var searchText: String = ""

    private let guideAccent = Color(red: 0.58, green: 0.84, blue: 1.00)
    private let optimalColor = Color(red: 0.44, green: 0.93, blue: 0.98)

    private var filteredMasters: [MasterStyle] {
        MasterPhotographyLibrary.allMasters.filter { master in
            let matchesDomain = (selectedDomain == nil) || (master.domain == selectedDomain)
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if q.isEmpty { return matchesDomain }
            return matchesDomain && (
                master.name.localizedCaseInsensitiveContains(q) ||
                master.origin.localizedCaseInsensitiveContains(q) ||
                master.schoolTitle.localizedCaseInsensitiveContains(q) ||
                master.philosophy.localizedCaseInsensitiveContains(q) ||
                master.domain.rawValue.localizedCaseInsensitiveContains(q)
            )
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.04, green: 0.07, blue: 0.12),
                        Color(red: 0.06, green: 0.09, blue: 0.15)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 12) {
                    // AI 自动大师总开关卡片
                    autoDirectorCard
                        .padding(.horizontal, 16)

                    // 8 大题材横向筛选栏
                    domainFilterBar

                    // 大师画廊卡片列表
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredMasters) { master in
                                masterCard(master)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 28)
                    }
                }
                .padding(.top, 8)
            }
            .navigationTitle("世界摄影大师灵感库")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜索大师、国家或题材（如 山、海、何藩）")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(guideAccent)
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - AI 自动匹配大师入口卡片

    private var autoDirectorCard: some View {
        let isAuto = camera.masterSelection.isAuto
        return Button {
            camera.selectMaster(nil)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(isAuto ? optimalColor.opacity(0.22) : Color.white.opacity(0.10))
                        .frame(width: 42, height: 42)
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(isAuto ? optimalColor : guideAccent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("AI 自动匹配世界大师")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        if isAuto {
                            Text("运行中")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(optimalColor)
                                .clipShape(Capsule())
                        }
                    }
                    Text("实时识别山/海/天/人/动物/静物，自动调度 24 位大师构图与影调")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.70))
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: isAuto ? "checkmark.circle.fill" : "chevron.right")
                    .font(.system(size: 18))
                    .foregroundColor(isAuto ? optimalColor : .white.opacity(0.4))
            }
            .padding(14)
            .background(Color.white.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isAuto ? optimalColor.opacity(0.7) : Color.white.opacity(0.12), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - 8 大题材筛选条

    private var domainFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                domainChip(title: "全部 (\(MasterPhotographyLibrary.allMasters.count))", symbol: "globe.asia.australia.fill", isSelected: selectedDomain == nil) {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedDomain = nil
                    }
                }
                ForEach(MasterSubjectDomain.allCases) { domain in
                    domainChip(title: domain.rawValue, symbol: domain.symbolName, isSelected: selectedDomain == domain) {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedDomain = domain
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func domainChip(title: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
            }
            .foregroundColor(isSelected ? .black : .white.opacity(0.85))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? guideAccent : Color.white.opacity(0.10))
            .clipShape(Capsule())
        }
    }

    // MARK: - 单张摄影大师卡片

    private func masterCard(_ master: MasterStyle) -> some View {
        let isLocked = camera.masterSelection.manualMaster?.id == master.id
        let isAutoActive = camera.masterSelection.isAuto && camera.feedback.activeMaster.id == master.id
        let rgb = master.tonePreset.swatchRGB
        let toneColor = Color(red: rgb.0, green: rgb.1, blue: rgb.2)

        return Button {
            camera.selectMaster(master)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(master.name)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)

                            Text(master.origin)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(guideAccent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(guideAccent.opacity(0.16))
                                .clipShape(Capsule())

                            if isLocked {
                                Text("已锁定")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(guideAccent)
                                    .clipShape(Capsule())
                            } else if isAutoActive {
                                Text("AI 推荐中")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(optimalColor)
                                    .clipShape(Capsule())
                            }
                        }

                        Text(master.schoolTitle)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.88))
                    }

                    Spacer()

                    // 影调色卡 + 画幅标签
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(toneColor)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 0.6))
                            Text(master.tonePreset.rawValue)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.82))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())

                        Text("画幅 \(master.preferredAspectRatio.rawValue)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }

                Text(master.philosophy)
                    .font(.system(size: 12.5))
                    .foregroundColor(.white.opacity(0.72))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(guideAccent)
                    Text(master.shootingTip)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(guideAccent.opacity(0.95))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(guideAccent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(14)
            .background(Color.white.opacity(isLocked ? 0.11 : 0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isLocked ? guideAccent.opacity(0.85) : Color.white.opacity(0.10), lineWidth: isLocked ? 1.5 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}
