import CoreImage
import Photos
import PhotosUI
import SwiftUI
import UIKit
import Vision

/// 「AI 暗房」废片拯救工作台：
/// 导入手机相册旧照 → AI 一键自动水平拉直 + 世界大师构图智能裁切 → 原图/成片滑动对比 → 32套 3D LUT + 胶片颗粒/光晕/暗角 + 4款高定水印相框导出
struct AIDarkroomView: View {
    let initialImage: UIImage?
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var originalImage: UIImage? = nil
    @State private var processedImage: UIImage? = nil

    @State private var selectedLUTID: String = "fuji_classic_chrome"
    @State private var selectedAspect: AspectRatioMode = .full
    @State private var selectedFrame: WatermarkFrameStyle = .swissWhite
    @State private var optics = FilmOpticsSettings.subtle
    @State private var aiAutoStraighten: Bool = false
    @State private var aiSmartMasterCrop: Bool = false
    @State private var detectedTiltDegrees: Double = 0
    @State private var detectedSubjectBox: CGRect? = nil

    @State private var splitRatio: CGFloat = 0.5
    @State private var showBeforeAfter: Bool = false
    @State private var isProcessing: Bool = false
    @State private var toastMsg: String? = nil

    // v5.0 旗舰离线暗房状态：3D 连续景深重对焦 + Real-ESRGAN 2× 超清 + 千类美学智能配片
    @State private var enable3DBokeh: Bool = false
    @State private var showDepthHeatmap: Bool = false
    @State private var depthFStop: Double = 1.8
    @State private var focusPoint: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var cachedDepthMap: DepthMapResult? = nil
    @State private var cachedDepthHeatmap: UIImage? = nil
    @State private var isComputingDepth: Bool = false

    @State private var enableSuperRes: Bool = false
    @State private var superResImage: UIImage? = nil
    @State private var isRunningSuperRes: Bool = false
    @State private var superResProgress: Double = 0.0

    @State private var sceneDiagnosis: AestheticSceneDiagnosis = .empty

    private let iceBlue = GSTheme.lakePrimary
    private let deepInk = GSTheme.deepInk

    var body: some View {
        NavigationStack {
            ZStack {
                GSTheme.sheetBackdrop

                GeometryReader { darkGeo in
                    if darkGeo.size.width > darkGeo.size.height {
                        // 横屏专业后期双栏工作台（左侧超大画布 + 右侧调色与 3D 景深/超分控制台）
                        HStack(spacing: 0) {
                            VStack(spacing: 0) {
                                canvasPreviewArea
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                aiRescueToolbar
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                            }
                            .frame(width: darkGeo.size.width * 0.56)

                            Divider().background(Color.white.opacity(0.10))

                            ScrollView(.vertical, showsIndicators: false) {
                                darkroomControlsPanel
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    } else {
                        VStack(spacing: 0) {
                            // 1. 顶部暗房主画布（支持原图/成片滑动分割对比）
                            canvasPreviewArea
                                .frame(maxHeight: .infinity)

                            // 2. AI 废片拯救快捷栏（一键水平拉直 + AI 黄金重构图 + 对比开关）
                            aiRescueToolbar
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)

                            // 3. 下方专业调色与光学面板
                            darkroomControlsPanel
                        }
                    }
                }

                if let toast = toastMsg {
                    VStack {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(deepInk)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(iceBlue)
                            .clipShape(Capsule())
                            .padding(.top, 14)
                        Spacer()
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle(loc.t("AI 暗房工作台", en: "AI Darkroom", ja: "AI 暗室スタジオ"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(loc.t("关闭", en: "Close", ja: "閉じる")) { dismiss() }
                        .foregroundColor(.white.opacity(0.85))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Image(systemName: "photo.badge.plus")
                                .foregroundColor(iceBlue)
                        }
                        if processedImage != nil {
                            Button(loc.t("保存", en: "Save", ja: "保存")) {
                                saveProcessedToLibrary()
                            }
                            .fontWeight(.bold)
                            .foregroundColor(iceBlue)
                        }
                    }
                }
            }
            .onAppear {
                if originalImage == nil, let initial = initialImage {
                    loadNewImage(initial)
                }
            }
            .onDisappear {
                // v5.0 内存守护：离开暗房立即卸载 3D 景深与超分大模型，将内存全量归还给 60fps 取景器
                DepthAnythingEngine.shared.unloadModel()
                DarkroomSuperResEngine.shared.unloadModel()
            }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run {
                            loadNewImage(img)
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - 主画布 + Before/After 滑动分割对比

    private var canvasPreviewArea: some View {
        ZStack {
            if let orig = originalImage, let proc = processedImage ?? originalImage {
                GeometryReader { geo in
                    let displayedImg = (showDepthHeatmap && cachedDepthHeatmap != nil) ? cachedDepthHeatmap! : proc
                    let fittedRect = Self.aspectFitRect(imageSize: displayedImg.size, in: geo.size)

                    ZStack {
                        Image(uiImage: displayedImg)
                            .resizable()
                            .scaledToFit()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .contentShape(Rectangle())
                            .onTapGesture { location in
                                guard enable3DBokeh, !showBeforeAfter, fittedRect.contains(location) else { return }
                                let nx = max(0.02, min(0.98, (location.x - fittedRect.minX) / max(1, fittedRect.width)))
                                let ny = max(0.02, min(0.98, (location.y - fittedRect.minY) / max(1, fittedRect.height)))
                                focusPoint = CGPoint(x: nx, y: ny)
                                AcousticHapticEngine.shared.playFocusLock()
                                reprocess()
                            }

                        // 3D 景深重对焦光学对焦环指示器
                        if enable3DBokeh && !showBeforeAfter {
                            let fx = fittedRect.minX + focusPoint.x * fittedRect.width
                            let fy = fittedRect.minY + focusPoint.y * fittedRect.height
                            ZStack {
                                Circle()
                                    .stroke(GSTheme.lakeGradient, lineWidth: 2)
                                    .frame(width: 44, height: 44)
                                    .shadow(color: GSTheme.lakePrimary.opacity(0.7), radius: 6)
                                Circle()
                                    .fill(GSTheme.lakePrimary)
                                    .frame(width: 6, height: 6)
                            }
                            .position(x: fx, y: fy)
                            .allowsHitTesting(false)
                        }

                        if showBeforeAfter {
                            Image(uiImage: orig)
                                .resizable()
                                .scaledToFit()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .mask(
                                    HStack(spacing: 0) {
                                        Rectangle().frame(width: geo.size.width * splitRatio)
                                        Spacer(minLength: 0)
                                    }
                                )

                            // 清透浅湖蓝液态分割线手柄
                            let xPos = geo.size.width * splitRatio
                            Rectangle()
                                .fill(GSTheme.lakeGradient)
                                .frame(width: 2, height: geo.size.height * 0.88)
                                .shadow(color: GSTheme.lakeMist.opacity(0.8), radius: 5)
                                .position(x: xPos, y: geo.size.height / 2)

                            Circle()
                                .fill(GSTheme.lakeGradient)
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle().stroke(Color.white.opacity(0.65), lineWidth: 1)
                                )
                                .overlay(
                                    Image(systemName: "chevron.left.and.right")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(deepInk)
                                )
                                .shadow(color: GSTheme.lakePrimary.opacity(0.5), radius: 8)
                                .position(x: xPos, y: geo.size.height / 2)
                                .gesture(
                                    DragGesture()
                                        .onChanged { val in
                                            splitRatio = max(0.08, min(0.92, val.location.x / max(1, geo.size.width)))
                                        }
                                )
                        }
                    }
                }
                .padding(14)

                // 顶部离线美学氛围智能诊断条（EfficientNet-V2-M）
                if !sceneDiagnosis.atmosphereTitle.isEmpty {
                    VStack {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(iceBlue)
                            Text("\(sceneDiagnosis.atmosphereTitle) · \(loc.t("美学", en: "Score", ja: "美学")) \(sceneDiagnosis.aestheticScore)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.92))
                            if selectedLUTID != sceneDiagnosis.recommendedLUTID,
                               let recLUT = FilmLUTLibrary.lut(by: sceneDiagnosis.recommendedLUTID) {
                                Button {
                                    selectedLUTID = recLUT.id
                                    reprocess()
                                } label: {
                                    Text(loc.t("配片: \(recLUT.localizedName)", en: "Apply \(recLUT.localizedName)", ja: "\(recLUT.localizedName)"))
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(deepInk)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(iceBlue)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.top, 6)
                        Spacer()
                    }
                }

                if isProcessing || isComputingDepth || isRunningSuperRes {
                    VStack(spacing: 8) {
                        ProgressView()
                            .tint(iceBlue)
                        if isRunningSuperRes {
                            Text(loc.t("AI 超清重建 \(Int(superResProgress * 100))%", en: "AI Super-Res \(Int(superResProgress * 100))%", ja: "AI 超解像 \(Int(superResProgress * 100))%"))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                        } else if isComputingDepth {
                            Text(loc.t("Depth Anything V2 3D 建模中…", en: "3D Depth Modeling…", ja: "3D 深度解析中…"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 40))
                        .foregroundColor(iceBlue)
                    Text(loc.t("导入手机相册旧照，GS 全域美学一键重构图与显影", en: "Import any photo for GS Universal Re-composition", ja: "写真を読み込みGS全域美学で再構図・現像"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.78))
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text(loc.t("从相册选择照片", en: "Choose from Photos", ja: "写真を選択"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(deepInk)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 11)
                            .background(iceBlue)
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    // MARK: - AI 智能重构图工具条

    private var aiRescueToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // v5.0 Depth Anything V2 真 3D 连续景深重对焦
                Button {
                    toggle3DBokeh()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "camera.aperture")
                        Text(enable3DBokeh
                             ? loc.t("3D景深 f/\(String(format: "%.1f", depthFStop))", en: "3D f/\(String(format: "%.1f", depthFStop))", ja: "3D f/\(String(format: "%.1f", depthFStop))")
                             : loc.t("3D 景深", en: "3D Depth", ja: "3D 深度"))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(enable3DBokeh ? deepInk : .white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(enable3DBokeh ? iceBlue : Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }

                if enable3DBokeh && cachedDepthHeatmap != nil {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showDepthHeatmap.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "cube.transparent")
                            Text(loc.t("深度图", en: "Map", ja: "深度図"))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(showDepthHeatmap ? deepInk : iceBlue)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(showDepthHeatmap ? iceBlue : iceBlue.opacity(0.14))
                        .clipShape(Capsule())
                    }
                }

                // v5.0 Real-ESRGAN x2+ 一键 AI 超清降噪
                Button {
                    toggleSuperRes()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkle.magnifyingglass")
                        Text(enableSuperRes
                             ? loc.t("AI超清 2× ✓", en: "AI 2× ✓", ja: "AI 2× ✓")
                             : loc.t("AI 超清 2×", en: "AI 2× HD", ja: "AI 超解像"))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(enableSuperRes ? deepInk : .white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(enableSuperRes ? iceBlue : Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }
                .disabled(isRunningSuperRes)

                Button {
                    aiAutoStraighten.toggle()
                    reprocess()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "level")
                        Text(aiAutoStraighten
                             ? loc.t("已拉直 \(String(format: "%.1f°", detectedTiltDegrees))", en: "Level \(String(format: "%.1f°", detectedTiltDegrees))", ja: "水平 \(String(format: "%.1f°", detectedTiltDegrees))")
                             : loc.t("AI 拉直", en: "Straighten", ja: "水平補正"))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(aiAutoStraighten ? deepInk : .white.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(aiAutoStraighten ? iceBlue : Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }

                Button {
                    aiSmartMasterCrop.toggle()
                    reprocess()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "crop.rotate")
                        Text(loc.t("智能重构", en: "Re-Crop", ja: "再構図"))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(aiSmartMasterCrop ? deepInk : .white.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(aiSmartMasterCrop ? iceBlue : Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showBeforeAfter.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.split.2x1")
                        Text(loc.t("对比", en: "Split", ja: "比較"))
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(showBeforeAfter ? deepInk : iceBlue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(showBeforeAfter ? iceBlue : iceBlue.opacity(0.14))
                    .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - LUT / 颗粒 / 光晕 / 画幅 / 相框调色板

    private var darkroomControlsPanel: some View {
        VStack(spacing: 12) {
            // 32 套 3D LUT 横向滚动条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FilmLUTLibrary.allLUTs) { lut in
                        let selected = selectedLUTID == lut.id
                        Button {
                            selectedLUTID = lut.id
                            reprocess()
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(red: lut.swatchR, green: lut.swatchG, blue: lut.swatchB))
                                    .frame(width: 8, height: 8)
                                Text(lut.localizedName)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                            }
                            .foregroundColor(selected ? deepInk : .white.opacity(0.86))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(selected ? iceBlue : Color.white.opacity(0.09))
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            // 3D 景深连续光圈滑轨（开启 3D 景深时展开，支持轻点画面任意位置重选对焦点）
            if enable3DBokeh {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(loc.t("3D 光学光圈（轻点照片可重选对焦点）", en: "3D Aperture (Tap photo to refocus)", ja: "3D 絞り（タップで再合焦）"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(GSTheme.lakeMist)
                        Spacer()
                        Text("f/\(String(format: "%.1f", depthFStop))")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(iceBlue)
                    }
                    GSOpticalSlider(
                        value: $depthFStop,
                        range: 1.0...11.0,
                        tickCount: 11,
                        onEditingChanged: { editing in
                            if !editing { reprocess() }
                        }
                    )
                }
                .padding(.horizontal, 16)
            }

            // 胶片光学三滑轨：颗粒 / 光晕 / 暗角
            HStack(spacing: 12) {
                miniSlider(title: loc.t("颗粒", en: "Grain", ja: "粒子"), value: $optics.grainAmount)
                miniSlider(title: loc.t("晕影", en: "Halation", ja: "ハレーション"), value: $optics.halationAmount)
                miniSlider(title: loc.t("暗角", en: "Vignette", ja: "周辺減光"), value: $optics.vignetteAmount)
            }
            .padding(.horizontal, 16)

            // 画幅 + 4 款水印相框快速切换
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AspectRatioMode.allCases) { ratio in
                        let sel = selectedAspect == ratio
                        Button {
                            selectedAspect = ratio
                            reprocess()
                        } label: {
                            Text(ratio.rawValue)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(sel ? deepInk : .white.opacity(0.8))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(sel ? iceBlue : Color.white.opacity(0.08))
                                .clipShape(Capsule())
                        }
                    }

                    Divider().frame(height: 16).background(Color.white.opacity(0.25))

                    ForEach(WatermarkFrameStyle.allCases) { frame in
                        let sel = selectedFrame == frame
                        Button {
                            selectedFrame = frame
                            reprocess()
                        } label: {
                            Text(frame.localizedName)
                                .font(.system(size: 11, weight: sel ? .bold : .medium))
                                .foregroundColor(sel ? deepInk : .white.opacity(0.8))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(sel ? .white : Color.white.opacity(0.08))
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 14)
        .gsLiquidGlassCard(cornerRadius: 22, highlighted: false, tintOpacity: 0.56, shadowRadius: 16)
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }

    private func miniSlider(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.76))
                Spacer()
                Text("\(Int(value.wrappedValue * 100))%")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(GSTheme.lakeMist)
            }
            GSOpticalSlider(
                value: value,
                range: 0...1,
                tickCount: 9,
                onEditingChanged: { editing in
                    if !editing { reprocess() }
                }
            )
        }
    }

    // MARK: - AI 视觉分析（检测倾角 + 主体位置）& 离线暗房渲染

    private func loadNewImage(_ img: UIImage) {
        let norm = MasterToneProcessor.normalizeOrientation(img)
        originalImage = norm
        cachedDepthMap = nil
        cachedDepthHeatmap = nil
        superResImage = nil
        enable3DBokeh = false
        showDepthHeatmap = false
        enableSuperRes = false
        focusPoint = CGPoint(x: 0.5, y: 0.5)
        sceneDiagnosis = .empty
        analyzePhotoForAIRescue(norm)
        reprocess()
    }

    private func toggle3DBokeh() {
        guard let orig = originalImage else { return }
        if enable3DBokeh {
            enable3DBokeh = false
            showDepthHeatmap = false
            reprocess()
            return
        }
        if cachedDepthMap != nil {
            enable3DBokeh = true
            reprocess()
            return
        }
        isComputingDepth = true
        DispatchQueue.global(qos: .userInitiated).async {
            let depth = DepthAnythingEngine.shared.estimateDepth(for: orig)
            let heatmap = depth?.generateHeatmapImage()
            DispatchQueue.main.async {
                self.isComputingDepth = false
                if let depth {
                    self.cachedDepthMap = depth
                    self.cachedDepthHeatmap = heatmap
                    self.enable3DBokeh = true
                    self.reprocess()
                } else {
                    self.showToast(self.loc.t("3D 景深模型未就绪", en: "3D Depth model unavailable", ja: "3D 深度モデル未対応"))
                }
            }
        }
    }

    private func toggleSuperRes() {
        guard let orig = originalImage else { return }
        if enableSuperRes {
            enableSuperRes = false
            reprocess()
            return
        }
        if superResImage != nil {
            enableSuperRes = true
            reprocess()
            return
        }
        isRunningSuperRes = true
        superResProgress = 0.0
        DispatchQueue.global(qos: .userInitiated).async {
            let enhanced = DarkroomSuperResEngine.shared.enhancePhoto(orig) { progress in
                DispatchQueue.main.async {
                    self.superResProgress = progress
                }
            }
            DispatchQueue.main.async {
                self.isRunningSuperRes = false
                if let enhanced {
                    self.superResImage = enhanced
                    self.enableSuperRes = true
                    self.showToast(self.loc.t("AI 2× 超清与夜景降噪完成", en: "AI 2× Super-Res Complete", ja: "AI 2× 超解像完了"))
                    self.reprocess()
                } else {
                    self.showToast(self.loc.t("AI 超清模型未就绪", en: "AI Super-Res unavailable", ja: "AI 超解像モデル未対応"))
                }
            }
        }
    }

    private func showToast(_ msg: String) {
        withAnimation { toastMsg = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if toastMsg == msg { withAnimation { toastMsg = nil } }
        }
    }

    private static func aspectFitRect(imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, container.width > 0, container.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let imgAspect = imageSize.width / imageSize.height
        let boxAspect = container.width / container.height
        if imgAspect > boxAspect {
            let w = container.width
            let h = w / imgAspect
            return CGRect(x: 0, y: (container.height - h) * 0.5, width: w, height: h)
        } else {
            let h = container.height
            let w = h * imgAspect
            return CGRect(x: (container.width - w) * 0.5, y: 0, width: w, height: h)
        }
    }

    private func analyzePhotoForAIRescue(_ image: UIImage) {
        guard let cg = image.cgImage else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let horizonReq = VNDetectHorizonRequest()
            let faceReq = VNDetectFaceRectanglesRequest()
            let salReq = VNGenerateAttentionBasedSaliencyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            try? handler.perform([horizonReq, faceReq, salReq])

            var tilt = 0.0
            if let h = horizonReq.results?.first, h.confidence > 0.3 {
                let deg = Double(h.angle) * 180.0 / .pi
                if abs(deg) <= 15.0 {
                    tilt = deg
                }
            }

            let box: CGRect?
            if let f = faceReq.results?.first?.boundingBox {
                box = CGRect(x: f.minX, y: 1.0 - f.maxY, width: f.width, height: f.height)
            } else if let s = salReq.results?.first?.salientObjects?.first?.boundingBox {
                box = CGRect(x: s.minX, y: 1.0 - s.maxY, width: s.width, height: s.height)
            } else {
                box = nil
            }

            let diagnosis = AestheticSceneAnalyzer.shared.analyze(image: image)

            DispatchQueue.main.async {
                self.detectedTiltDegrees = tilt
                self.detectedSubjectBox = box
                self.sceneDiagnosis = diagnosis
            }
        }
    }

    private func reprocess() {
        guard let orig = originalImage else { return }
        isProcessing = true

        let lutID = selectedLUTID
        let aspect = selectedAspect
        let frame = selectedFrame
        let currentOptics = optics
        let straighten = aiAutoStraighten
        let smartCrop = aiSmartMasterCrop
        let tiltDeg = detectedTiltDegrees
        let subjBox = detectedSubjectBox
        let use3DBokeh = enable3DBokeh
        let depthMap = cachedDepthMap
        let fStop = depthFStop
        let fPoint = focusPoint
        let baseImg = (enableSuperRes ? (superResImage ?? orig) : orig)
        let diagScore = sceneDiagnosis.aestheticScore

        DispatchQueue.global(qos: .userInitiated).async {
            var working = baseImg
            if use3DBokeh, let depthMap {
                working = DepthAnythingEngine.shared.renderContinuousBokeh(
                    image: working,
                    depth: depthMap,
                    focusPoint: fPoint,
                    apertureFStop: fStop
                )
            }
            if straighten && abs(tiltDeg) > 0.3 {
                working = Self.straightenImage(working, degrees: -tiltDeg)
            }
            if smartCrop, let subj = subjBox {
                working = Self.goldenMasterSmartCrop(working, subjectBox: subj)
            }

            let graded = MasterToneProcessor.processCapturedImage(
                working,
                lutID: lutID,
                fallbackPreset: .natural,
                optics: currentOptics,
                aspectRatio: aspect,
                isColorEnabled: true
            )

            let lutName = FilmLUTLibrary.lut(by: lutID)?.localizedName ?? "GS Film"
            let meta = CapturedPhotoMetadata(
                deviceName: DeviceCapabilityManager.shared.watermarkDeviceName,
                focalLengthMM: 35,
                aperture: use3DBokeh ? "f/\(String(format: "%.1f", fStop))" : "f/1.8",
                shutterSpeed: "1/125s",
                iso: 100,
                masterName: use3DBokeh ? "3D Optical Darkroom" : (smartCrop ? "GS Universal Crop" : "GS Darkroom"),
                lutName: lutName,
                compositionScore: diagScore > 0 ? diagScore : 94,
                masterCritique: "",
                aspectRatio: aspect,
                timestamp: Date()
            )
            let finalImg = WatermarkRenderer.render(image: graded, style: frame, metadata: meta)

            DispatchQueue.main.async {
                self.processedImage = finalImg
                self.isProcessing = false
            }
        }
    }

    /// 自动旋转拉直并无黑边微放大裁切
    private static func straightenImage(_ image: UIImage, degrees: Double) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let rad = CGFloat(degrees * .pi / 180.0)
        let w = CGFloat(cg.width)
        let h = CGFloat(cg.height)
        let zoom = 1.0 + abs(sin(rad)) * 1.15
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { ctx in
            let c = ctx.cgContext
            c.translateBy(x: w / 2, y: h / 2)
            c.rotate(by: rad)
            c.scaleBy(x: zoom, y: zoom)
            c.draw(cg, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
    }

    /// AI 大师黄金比例智能重构图裁切（将主体稳妥落位到最近的 0.382 / 0.618 黄金交点）
    private static func goldenMasterSmartCrop(_ image: UIImage, subjectBox: CGRect) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let w = CGFloat(cg.width)
        let h = CGFloat(cg.height)
        let cropW = w * 0.84
        let cropH = h * 0.84

        // 让主体中心落位在黄金分割点 (0.382 或 0.618)
        let targetRelX: CGFloat = subjectBox.midX < 0.5 ? 0.382 : 0.618
        let targetRelY: CGFloat = 0.382
        let desiredOriginX = subjectBox.midX * w - cropW * targetRelX
        let desiredOriginY = subjectBox.midY * h - cropH * targetRelY

        let clampedX = max(0, min(w - cropW, desiredOriginX))
        let clampedY = max(0, min(h - cropH, desiredOriginY))
        let rect = CGRect(x: clampedX, y: clampedY, width: cropW, height: cropH).integral
        guard let cropped = cg.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: 1.0, orientation: .up)
    }

    private func saveProcessedToLibrary() {
        guard let img = processedImage, let data = img.jpegData(compressionQuality: 0.95) else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: data, options: nil)
            }) { success, _ in
                DispatchQueue.main.async {
                    let msg = success
                        ? loc.t("暗房成片已保存至相册", en: "Exported to Photos", ja: "写真に書き出しました")
                        : loc.t("保存失败", en: "Save failed", ja: "保存に失敗しました")
                    withAnimation { toastMsg = msg }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        if toastMsg == msg { withAnimation { toastMsg = nil } }
                    }
                }
            }
        }
    }
}
