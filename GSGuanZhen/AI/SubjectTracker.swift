import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import QuartzCore

/// 标准 Casiez One-Euro 自适应低通滤波器（静止极稳零微抖，运镜跟手零拖尾）
final class OneEuroFilter1D {
    private var minCutoff: Double
    private var beta: Double
    private let dCutoff: Double

    private var prevValue: Double?
    private var prevDerivative: Double = 0
    private var prevTime: CFTimeInterval?

    init(minCutoff: Double = 1.15, beta: Double = 0.085, dCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.dCutoff = dCutoff
    }

    func updateTuning(minCutoff: Double, beta: Double) {
        self.minCutoff = minCutoff
        self.beta = beta
    }

    func reset() {
        prevValue = nil
        prevDerivative = 0
        prevTime = nil
    }

    func seed(_ value: Double, timestamp: CFTimeInterval) {
        prevValue = value
        prevDerivative = 0
        prevTime = timestamp
    }

    func filter(_ value: Double, timestamp: CFTimeInterval) -> Double {
        guard let prevVal = prevValue, let prevT = prevTime else {
            seed(value, timestamp: timestamp)
            return value
        }

        let dt = max(1.0 / 120.0, min(0.25, timestamp - prevT))
        let rawDeriv = (value - prevVal) / dt
        let aD = Self.alpha(cutoff: dCutoff, dt: dt)
        let smoothDeriv = aD * rawDeriv + (1.0 - aD) * prevDerivative

        let cutoff = minCutoff + beta * abs(smoothDeriv)
        let a = Self.alpha(cutoff: cutoff, dt: dt)
        let filtered = a * value + (1.0 - a) * prevVal

        prevValue = filtered
        prevDerivative = smoothDeriv
        prevTime = timestamp
        return filtered
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1.0 / (2.0 * Double.pi * max(0.01, cutoff))
        return 1.0 / (1.0 + tau / dt)
    }
}

/// 零内存分配像素色彩指纹（直接采样 BGRA 像素缓冲，单次耗时 < 0.05ms）：
/// 用于锁定目标的身份校验与光流防劫持，防止移动物体从镜头前掠过时“夺舍”锁定框。
struct ColorSignature {
    var r: Double
    var g: Double
    var b: Double
    /// 6 通道色相/中性灰归一化直方图（红、黄、绿、青、蓝/紫、低饱和中性色）
    var bins: (Double, Double, Double, Double, Double, Double)

    func similarity(to other: ColorSignature) -> Double {
        let rgbDist = abs(r - other.r) + abs(g - other.g) + abs(b - other.b)
        let rgbSim = max(0.0, 1.0 - rgbDist / 1.35)
        let histInter = min(bins.0, other.bins.0)
            + min(bins.1, other.bins.1)
            + min(bins.2, other.bins.2)
            + min(bins.3, other.bins.3)
            + min(bins.4, other.bins.4)
            + min(bins.5, other.bins.5)
        return max(0.0, min(1.0, rgbSim * 0.55 + histInter * 0.45))
    }

    func blended(with other: ColorSignature, alpha: Double) -> ColorSignature {
        let inv = 1.0 - alpha
        return ColorSignature(
            r: r * inv + other.r * alpha,
            g: g * inv + other.g * alpha,
            b: b * inv + other.b * alpha,
            bins: (
                bins.0 * inv + other.bins.0 * alpha,
                bins.1 * inv + other.bins.1 * alpha,
                bins.2 * inv + other.bins.2 * alpha,
                bins.3 * inv + other.bins.3 * alpha,
                bins.4 * inv + other.bins.4 * alpha,
                bins.5 * inv + other.bins.5 * alpha
            )
        )
    }

    /// 从 32BGRA 传感器帧直接提取目标内核 60% 区域的色彩指纹（避开边缘背景污染）
    static func extract(
        from pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        screenBox: CGRect,
        visibleSensorRect: CGRect
    ) -> ColorSignature? {
        guard CVPixelBufferGetPixelFormatType(pixelBuffer) == kCVPixelFormatType_32BGRA else {
            return nil
        }

        let sensorBox = CGRect(
            x: visibleSensorRect.minX + screenBox.minX * visibleSensorRect.width,
            y: visibleSensorRect.minY + screenBox.minY * visibleSensorRect.height,
            width: screenBox.width * visibleSensorRect.width,
            height: screenBox.height * visibleSensorRect.height
        )
        guard sensorBox.width >= 0.015, sensorBox.height >= 0.015 else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width > 4, height > 4 else { return nil }

        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        let grid = 5
        var sumR = 0.0, sumG = 0.0, sumB = 0.0
        var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0
        var count = 0.0

        // 采样边界框内部 20%~80% 核心区（避免背景混入）
        for iy in 0..<grid {
            let fy = 0.20 + (Double(iy) / Double(grid - 1)) * 0.60
            let v = Double(sensorBox.minY) + fy * Double(sensorBox.height)
            for ix in 0..<grid {
                let fx = 0.20 + (Double(ix) / Double(grid - 1)) * 0.60
                let u = Double(sensorBox.minX) + fx * Double(sensorBox.width)

                // 将竖屏传感器坐标 (u, v) 映射到原始横屏 CVPixelBuffer 坐标 (bx, by)
                let bx: Double
                let by: Double
                switch orientation {
                case .right:
                    bx = v
                    by = 1.0 - u
                case .leftMirrored:
                    bx = v
                    by = u
                case .left:
                    bx = 1.0 - v
                    by = u
                default:
                    bx = u
                    by = v
                }

                let px = max(0, min(width - 1, Int(bx * Double(width - 1))))
                let py = max(0, min(height - 1, Int(by * Double(height - 1))))
                let offset = py * bytesPerRow + px * 4

                let bVal = Double(ptr[offset]) / 255.0
                let gVal = Double(ptr[offset + 1]) / 255.0
                let rVal = Double(ptr[offset + 2]) / 255.0

                sumR += rVal
                sumG += gVal
                sumB += bVal
                count += 1.0

                let maxC = max(rVal, max(gVal, bVal))
                let minC = min(rVal, min(gVal, bVal))
                let delta = maxC - minC
                let sat = maxC > 0.001 ? (delta / maxC) : 0.0

                if sat < 0.16 || maxC < 0.10 {
                    b5 += 1.0 // 中性灰/黑/白
                } else {
                    var hue: Double
                    if maxC == rVal {
                        hue = ((gVal - bVal) / delta).truncatingRemainder(dividingBy: 6.0)
                    } else if maxC == gVal {
                        hue = ((bVal - rVal) / delta) + 2.0
                    } else {
                        hue = ((rVal - gVal) / delta) + 4.0
                    }
                    hue *= 60.0
                    if hue < 0 { hue += 360.0 }

                    if hue < 36 || hue >= 324 {
                        b0 += 1.0 // 红/肤色暖调
                    } else if hue < 90 {
                        b1 += 1.0 // 黄/橙
                    } else if hue < 165 {
                        b2 += 1.0 // 绿
                    } else if hue < 225 {
                        b3 += 1.0 // 青/湖蓝
                    } else {
                        b4 += 1.0 // 蓝/紫
                    }
                }
            }
        }

        guard count > 0 else { return nil }
        return ColorSignature(
            r: sumR / count,
            g: sumG / count,
            b: sumB / count,
            bins: (b0 / count, b1 / count, b2 / count, b3 / count, b4 / count, b5 / count)
        )
    }
}

/// 统一送入 ByteTrack 的多引擎候选目标（屏幕可见归一化坐标 [0, 1]×[0, 1]）
struct DetectionCandidate {
    let boundingBox: CGRect
    let anchor: CGPoint
    let label: String
    let rawClass: String
    let kind: TrackedSubjectKind
    let confidence: Float
    let isBackgroundFurniture: Bool
    let colorSignature: ColorSignature?
    let visualEmbedding: VisualEmbedding?

    init(
        boundingBox: CGRect,
        anchor: CGPoint,
        label: String,
        rawClass: String,
        kind: TrackedSubjectKind,
        confidence: Float,
        isBackgroundFurniture: Bool,
        colorSignature: ColorSignature?,
        visualEmbedding: VisualEmbedding? = nil
    ) {
        self.boundingBox = boundingBox
        self.anchor = anchor
        self.label = label
        self.rawClass = rawClass
        self.kind = kind
        self.confidence = confidence
        self.isBackgroundFurniture = isBackgroundFurniture
        self.colorSignature = colorSignature
        self.visualEmbedding = visualEmbedding
    }
}

/// ByteTrack 风格多目标持久化追踪器（v8.0 DINOv2 双原型神经视觉 Re-ID 死锁 + 全画幅遮挡重寻 + 变焦防飞框）：
/// - 手动锁定：死锁类别 + 尺寸比例 + 像素色彩指纹 + DINOv2-Small 384D 双原型视觉指纹（初始不可变原型 + 慢速光影自适应原型）；
///   被柱子/路人完全遮挡后即便目标从画面另一侧走出，也能凭借神经外观余弦相似度精准重连，彻底根治夺舍与走丢。
/// - 自动模式：融合神经外观一致性极度保守死守当前构图主体，防止在两位路人或前景背景间反复乱跳。
final class SubjectTracker {
    private struct Track {
        let id: Int
        var boundingBox: CGRect
        var anchorOffset: CGPoint // 锚点相对框左上角的归一化偏移 [0,1]，如人像眼部约 (0.5, 0.40)
        var rawClass: String
        var displayLabel: String
        var kind: TrackedSubjectKind
        var confidence: Float
        var isBackgroundFurniture: Bool
        var hitStreak: Int
        var firstSeenTime: CFTimeInterval
        var lastSeenTime: CFTimeInterval
        var classVotes: [String: Double]
        var labelByClass: [String: String]
        var velocity: CGVector // 屏幕空间速度 (units/sec)
        var colorSignature: ColorSignature?
        /// 不可变初始 DINOv2 外观原型（锁定或确认首帧冻结，永不因遮挡或短暂侧身而漂移）
        var anchorEmbedding: VisualEmbedding?
        /// 慢速自适应 DINOv2 外观原型（平滑跟随转身与环境光变化）
        var adaptiveEmbedding: VisualEmbedding?
        var lockedSize: CGSize?
        var lockedClass: String?
        var lockedKind: TrackedSubjectKind?
        var isOccluded: Bool
        var needsSignatureCapture: Bool
        var needsEmbeddingCapture: Bool
        var needsMaskRefinement: Bool

        var anchor: CGPoint {
            CGPoint(
                x: max(0, min(1, boundingBox.minX + boundingBox.width * anchorOffset.x)),
                y: max(0, min(1, boundingBox.minY + boundingBox.height * anchorOffset.y))
            )
        }

        var speed: Double {
            hypot(Double(velocity.dx), Double(velocity.dy))
        }

        /// 双原型 DINOv2 神经外观相似度：兼顾初始原型防漂移与自适应原型耐转身
        func embeddingSimilarity(to other: VisualEmbedding) -> Double? {
            if let anchor = anchorEmbedding, let adapt = adaptiveEmbedding {
                let sAnchor = anchor.cosineSimilarity(to: other)
                let sAdapt = adapt.cosineSimilarity(to: other)
                return max(sAnchor, sAnchor * 0.52 + sAdapt * 0.48)
            } else if let anchor = anchorEmbedding {
                return anchor.cosineSimilarity(to: other)
            } else if let adapt = adaptiveEmbedding {
                return adapt.cosineSimilarity(to: other)
            }
            return nil
        }
    }

    private var tracks: [Track] = []
    private var nextTrackID: Int = 1

    private var primaryTrackID: Int? = nil
    private var userLockedTrackID: Int? = nil

    private var lastPredictTime: CFTimeInterval = 0

    // 主追踪目标专属高频 One-Euro 滤波器（静止极稳零微抖，运镜高 beta 零滞后跟手）
    private let fx = OneEuroFilter1D(minCutoff: 1.45, beta: 0.26, dCutoff: 1.0)
    private let fy = OneEuroFilter1D(minCutoff: 1.45, beta: 0.26, dCutoff: 1.0)
    private let fBoxX = OneEuroFilter1D(minCutoff: 1.25, beta: 0.22, dCutoff: 1.0)
    private let fBoxY = OneEuroFilter1D(minCutoff: 1.25, beta: 0.22, dCutoff: 1.0)
    private let fBoxW = OneEuroFilter1D(minCutoff: 0.95, beta: 0.14, dCutoff: 1.0)
    private let fBoxH = OneEuroFilter1D(minCutoff: 0.95, beta: 0.14, dCutoff: 1.0)

    private var lastFilteredAnchor: CGPoint? = nil
    private var lastFilteredBox: CGRect? = nil
    private var filteredTrackID: Int? = nil
    private var anchorDeadzone: CGFloat = 0.0022
    private var consecutiveColorMismatchCount: Int = 0
    /// 切镜头/变焦保护期截止时间：期间暂停光流与跳点惩罚，等待新焦段首拍检测自然对齐，杜绝框乱飞
    private var zoomTransitionUntil: CFTimeInterval = 0

    /// 供 VisionAnalyzer 检查当前是否需要刷新底层 VNTrackObjectRequest
    private(set) var activeTrackingSeedID: Int? = nil

    func applySensitivity(_ sensitivity: AITrackingSensitivity) {
        let fastBeta = max(0.22, sensitivity.beta * 2.2)
        let baseCutoff = max(1.25, sensitivity.minCutoff * 1.15)
        fx.updateTuning(minCutoff: baseCutoff, beta: fastBeta)
        fy.updateTuning(minCutoff: baseCutoff, beta: fastBeta)
        fBoxX.updateTuning(minCutoff: baseCutoff * 0.86, beta: fastBeta * 0.84)
        fBoxY.updateTuning(minCutoff: baseCutoff * 0.86, beta: fastBeta * 0.84)
        fBoxW.updateTuning(minCutoff: baseCutoff * 0.72, beta: fastBeta * 0.58)
        fBoxH.updateTuning(minCutoff: baseCutoff * 0.72, beta: fastBeta * 0.58)
        anchorDeadzone = CGFloat(min(0.0024, sensitivity.anchorDeadzone))
    }

    func reset() {
        tracks.removeAll()
        primaryTrackID = nil
        userLockedTrackID = nil
        lastPredictTime = 0
        activeTrackingSeedID = nil
        consecutiveColorMismatchCount = 0
        zoomTransitionUntil = 0
        resetFilters()
    }

    /// 切换焦段（0.5× / 1× / 2× / 3×）或剧烈变焦时调用：清空残留光流金字塔与速度向量，平滑过渡防飞框
    func notifyZoomTransition(timestamp: CFTimeInterval) {
        activeTrackingSeedID = nil
        consecutiveColorMismatchCount = 0
        zoomTransitionUntil = timestamp + 0.42
        for i in tracks.indices {
            tracks[i].velocity = .zero
            // 变焦后目标在屏幕上的绝对尺寸会按倍率缩放，释放旧尺寸硬约束但保留 DINOv2 外观指纹与类别死锁
            tracks[i].lockedSize = nil
        }
    }

    /// 当前是否存在需要 DINOv2 视觉 Re-ID 护航的锁定/活跃主目标
    var hasActiveNeuralTarget: Bool {
        guard let pid = userLockedTrackID ?? primaryTrackID else { return false }
        return tracks.contains(where: { $0.id == pid })
    }

    /// 供 VisionAnalyzer 在高/中频首帧为当前主目标补采 DINOv2 384D 视觉外观指纹
    func capturePendingEmbeddingIfNeeded(_ extractor: (CGRect) -> VisualEmbedding?) {
        guard let pid = userLockedTrackID ?? primaryTrackID,
              let idx = tracks.firstIndex(where: { $0.id == pid }),
              tracks[idx].needsEmbeddingCapture || tracks[idx].anchorEmbedding == nil else {
            return
        }
        guard !tracks[idx].isOccluded else { return }
        if let emb = extractor(tracks[idx].boundingBox) {
            if tracks[idx].anchorEmbedding == nil {
                tracks[idx].anchorEmbedding = emb
            }
            tracks[idx].adaptiveEmbedding = emb
            tracks[idx].needsEmbeddingCapture = false
        }
    }

    private func resetFilters() {
        fx.reset(); fy.reset()
        fBoxX.reset(); fBoxY.reset(); fBoxW.reset(); fBoxH.reset()
        lastFilteredAnchor = nil
        lastFilteredBox = nil
        filteredTrackID = nil
    }

    var hasUserLock: Bool {
        userLockedTrackID != nil
    }

    /// 检查当前手锁目标是否等待首帧前景实例掩码精修轮廓
    var pendingManualLockCenter: CGPoint? {
        guard let lockedID = userLockedTrackID,
              let track = tracks.first(where: { $0.id == lockedID }),
              track.needsMaskRefinement else {
            return nil
        }
        return CGPoint(x: track.boundingBox.midX, y: track.boundingBox.midY)
    }

    /// 用 iOS 17+ 像素级前景抠图轮廓精修刚双击创建的手动锁框，突破 YOLO 80 类限制
    func applyMaskRefinementIfNeeded(
        subject: ForegroundSubject?,
        signatureExtractor: (CGRect) -> ColorSignature?,
        timestamp: CFTimeInterval
    ) -> CGRect? {
        guard let lockedID = userLockedTrackID,
              let idx = tracks.firstIndex(where: { $0.id == lockedID }),
              tracks[idx].needsMaskRefinement else {
            return nil
        }
        tracks[idx].needsMaskRefinement = false

        guard let subject else { return nil }
        let refinedBox = Self.clampRectToScreen(subject.boundingBox)
        let relX = refinedBox.width > 0.001
            ? max(0.15, min(0.85, (subject.maskCentroid.x - refinedBox.minX) / refinedBox.width))
            : 0.5
        let relY = refinedBox.height > 0.001
            ? max(0.15, min(0.85, (subject.maskCentroid.y - refinedBox.minY) / refinedBox.height))
            : 0.5

        tracks[idx].boundingBox = refinedBox
        tracks[idx].anchorOffset = CGPoint(x: relX, y: relY)
        tracks[idx].lockedSize = refinedBox.size
        tracks[idx].displayLabel = subject.label
        tracks[idx].colorSignature = signatureExtractor(refinedBox)
        tracks[idx].needsSignatureCapture = false
        tracks[idx].anchorEmbedding = nil
        tracks[idx].adaptiveEmbedding = nil
        tracks[idx].needsEmbeddingCapture = true
        tracks[idx].lastSeenTime = timestamp
        activeTrackingSeedID = nil // 强制用精修后的轮廓重新播种光流
        seedFilters(box: refinedBox, anchor: tracks[idx].anchor, trackID: lockedID, timestamp: timestamp)
        return refinedBox
    }

    /// 供 VisionAnalyzer 在首帧自动为刚创建的手动锁定框补采像素色彩指纹
    func capturePendingSignatureIfNeeded(_ extractor: (CGRect) -> ColorSignature?) {
        guard let pid = userLockedTrackID ?? primaryTrackID,
              let idx = tracks.firstIndex(where: { $0.id == pid }),
              tracks[idx].needsSignatureCapture || tracks[idx].colorSignature == nil else {
            return
        }
        if let sig = extractor(tracks[idx].boundingBox) {
            tracks[idx].colorSignature = sig
            tracks[idx].needsSignatureCapture = false
        }
    }

    /// 双击屏幕（屏幕可见归一化坐标 [0,1]×[0,1]）即时死锁对应目标或新建精密前景锁框
    @discardableResult
    func lockAtScreenPoint(_ point: CGPoint, timestamp: CFTimeInterval) -> TrackedSubjectState? {
        consecutiveColorMismatchCount = 0
        // 先清理旧的纯手动框，避免冗余堆积
        if let oldLockID = userLockedTrackID {
            tracks.removeAll { $0.id == oldLockID && $0.kind == .manualBox }
        }

        // 1. 优先命中已有非大面积背景家具追踪框（面积最小/最贴合优先）
        let hits = tracks
            .filter { track in
                let area = track.boundingBox.width * track.boundingBox.height
                if track.isBackgroundFurniture && area > 0.42 { return false }
                return track.boundingBox.insetBy(dx: -0.035, dy: -0.035).contains(point)
            }
            .sorted { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) }

        if let hit = hits.first, let idx = tracks.firstIndex(where: { $0.id == hit.id }) {
            tracks[idx].lockedSize = tracks[idx].boundingBox.size
            tracks[idx].lockedKind = tracks[idx].kind
            tracks[idx].lockedClass = (tracks[idx].rawClass == "manual_lock" || tracks[idx].rawClass == "foreground_subject")
                ? nil
                : tracks[idx].rawClass
            tracks[idx].isOccluded = false
            tracks[idx].needsSignatureCapture = (tracks[idx].colorSignature == nil)
            tracks[idx].needsEmbeddingCapture = (tracks[idx].anchorEmbedding == nil)
            tracks[idx].needsMaskRefinement = false
            tracks[idx].lastSeenTime = timestamp

            userLockedTrackID = hit.id
            primaryTrackID = hit.id
            activeTrackingSeedID = nil // 强制重新锚定光流
            seedFilters(box: tracks[idx].boundingBox, anchor: tracks[idx].anchor, trackID: hit.id, timestamp: timestamp)
            return makeOutput(for: tracks[idx], filteredBox: tracks[idx].boundingBox, filteredAnchor: tracks[idx].anchor)
        }

        // 2. 若双击处暂无检测框，以点击点为中心创建紧凑 12%×12% 精密光流锁框，并请求首帧 iOS 17+ 前景抠图自动贴合真实轮廓
        let boxSize: CGFloat = 0.12
        let x = max(0.02, min(1.0 - boxSize - 0.02, point.x - boxSize * 0.5))
        let y = max(0.02, min(1.0 - boxSize - 0.02, point.y - boxSize * 0.5))
        let manualRect = CGRect(x: x, y: y, width: boxSize, height: boxSize)
        let manualLabel = LocalizationManager.shared.t("锁定主体", en: "Locked Subject", ja: "ロック対象")

        let id = nextTrackID
        nextTrackID += 1
        let track = Track(
            id: id,
            boundingBox: manualRect,
            anchorOffset: CGPoint(x: 0.5, y: 0.5),
            rawClass: "manual_lock",
            displayLabel: manualLabel,
            kind: .manualBox,
            confidence: 0.99,
            isBackgroundFurniture: false,
            hitStreak: 3,
            firstSeenTime: timestamp,
            lastSeenTime: timestamp,
            classVotes: ["manual_lock": 3.0],
            labelByClass: ["manual_lock": manualLabel],
            velocity: .zero,
            colorSignature: nil,
            anchorEmbedding: nil,
            adaptiveEmbedding: nil,
            lockedSize: manualRect.size,
            lockedClass: nil,
            lockedKind: .manualBox,
            isOccluded: false,
            needsSignatureCapture: true,
            needsEmbeddingCapture: true,
            needsMaskRefinement: true
        )
        tracks.append(track)
        userLockedTrackID = id
        primaryTrackID = id
        activeTrackingSeedID = nil
        seedFilters(box: manualRect, anchor: track.anchor, trackID: id, timestamp: timestamp)
        return makeOutput(for: track, filteredBox: manualRect, filteredAnchor: track.anchor)
    }

    func unlock() {
        consecutiveColorMismatchCount = 0
        if let lockedID = userLockedTrackID {
            tracks.removeAll { $0.id == lockedID && $0.kind == .manualBox }
            if let idx = tracks.firstIndex(where: { $0.id == lockedID }) {
                tracks[idx].lockedSize = nil
                tracks[idx].lockedClass = nil
                tracks[idx].lockedKind = nil
                tracks[idx].isOccluded = false
                tracks[idx].needsMaskRefinement = false
            }
        }
        userLockedTrackID = nil
        activeTrackingSeedID = nil
    }

    /// 中频检测节拍（~2.2–3.3fps）：执行身份校验 ByteTrack 关联、遮挡等待与极度保守主目标选举
    func updateDetections(
        _ candidates: [DetectionCandidate],
        timestamp: CFTimeInterval
    ) {
        var matchedTrackIndices = Set<Int>()
        var matchedCandIndices = Set<Int>()

        // 构建所有有效且通过身份/尺寸/色彩三重校验的 (track, candidate) 匹配对
        struct MatchPair {
            let trackIdx: Int
            let candIdx: Int
            let score: Double
        }
        var pairs: [MatchPair] = []
        for (ti, track) in tracks.enumerated() {
            let isLocked = (track.id == userLockedTrackID)
            let isPrimary = (track.id == primaryTrackID)
            let tCenter = CGPoint(x: track.boundingBox.midX, y: track.boundingBox.midY)
            let hasNeuralProto = (track.anchorEmbedding != nil || track.adaptiveEmbedding != nil)
            let inZoomWindow = timestamp < zoomTransitionUntil

            // v8.0 全画幅神经重寻：手锁目标被遮挡且具备 DINOv2 外观原型时，允许在全画幅内搜寻原主体（需通过高阈值余弦相似度验证）
            let maxDist: Double
            if inZoomWindow && (isLocked || isPrimary) {
                maxDist = 0.55
            } else if isLocked && track.isOccluded {
                maxDist = hasNeuralProto ? 0.88 : 0.30
            } else {
                maxDist = 0.17
            }

            for (ci, cand) in candidates.enumerated() {
                let iouVal = Double(Self.iou(track.boundingBox, cand.boundingBox))
                let cCenter = CGPoint(x: cand.boundingBox.midX, y: cand.boundingBox.midY)
                let dist = Double(hypot(tCenter.x - cCenter.x, tCenter.y - cCenter.y))
                guard iouVal >= 0.14 || dist <= maxDist else { continue }

                // 身份四重门控（类别 + 尺寸比例 + 色彩指纹 + DINOv2 神经外观余弦相似度），彻底杜绝闯入物体夺舍原追踪 ID
                guard isCandidateCompatible(
                    cand,
                    with: track,
                    isLocked: isLocked,
                    isPrimary: isPrimary,
                    isZoomTransition: inZoomWindow
                ) else { continue }

                let distScore = max(0.0, 1.0 - dist / (maxDist + 0.08))
                let classBonus: Double = (track.rawClass == cand.rawClass || track.kind == cand.kind) ? 0.16 : 0.0
                let colorBonus: Double
                if let tSig = track.colorSignature, let cSig = cand.colorSignature {
                    colorBonus = tSig.similarity(to: cSig) * 0.18
                } else {
                    colorBonus = 0.0
                }
                let neuralBonus: Double
                if let cEmb = cand.visualEmbedding, let embSim = track.embeddingSimilarity(to: cEmb) {
                    neuralBonus = embSim * 0.46
                } else {
                    neuralBonus = 0.0
                }

                // 远距遮挡全画幅重寻时，要求极高 DINOv2 相似度（>= 0.68），绝不误吸画面另一侧的路人
                if isLocked && track.isOccluded && dist > 0.28 {
                    guard let cEmb = cand.visualEmbedding,
                          let embSim = track.embeddingSimilarity(to: cEmb),
                          embSim >= 0.68 else {
                        continue
                    }
                }

                let score = iouVal * 0.54 + distScore * 0.24 + classBonus + colorBonus + neuralBonus
                let minScore: Double = (isLocked && track.isOccluded) ? 0.36 : 0.28
                if score >= minScore {
                    pairs.append(MatchPair(trackIdx: ti, candIdx: ci, score: score))
                }
            }
        }
        pairs.sort { $0.score > $1.score }

        for pair in pairs {
            guard !matchedTrackIndices.contains(pair.trackIdx),
                  !matchedCandIndices.contains(pair.candIdx) else { continue }
            matchedTrackIndices.insert(pair.trackIdx)
            matchedCandIndices.insert(pair.candIdx)

            let cand = candidates[pair.candIdx]
            var track = tracks[pair.trackIdx]
            let isLocked = (track.id == userLockedTrackID)

            let dt = max(0.05, timestamp - track.lastSeenTime)
            let prevCenter = CGPoint(x: track.boundingBox.midX, y: track.boundingBox.midY)
            let nextCenter = CGPoint(x: cand.boundingBox.midX, y: cand.boundingBox.midY)
            track.velocity = CGVector(
                dx: (nextCenter.x - prevCenter.x) / dt,
                dy: (nextCenter.y - prevCenter.y) / dt
            )

            // 温和融合边界框，避免单帧抖动框引发视觉跳动
            let blend: CGFloat = (track.kind == .manualBox) ? 0.32 : (track.isOccluded ? 0.72 : 0.56)
            track.boundingBox = Self.lerpRect(track.boundingBox, cand.boundingBox, t: blend)

            // 更新相对锚点偏移（例如人像精确眼部位置或前景像素质心）
            let relX = cand.boundingBox.width > 0.001
                ? max(0.1, min(0.9, (cand.anchor.x - cand.boundingBox.minX) / cand.boundingBox.width))
                : 0.5
            let relY = cand.boundingBox.height > 0.001
                ? max(0.1, min(0.9, (cand.anchor.y - cand.boundingBox.minY) / cand.boundingBox.height))
                : 0.5
            track.anchorOffset = CGPoint(
                x: track.anchorOffset.x * 0.45 + relX * 0.55,
                y: track.anchorOffset.y * 0.45 + relY * 0.55
            )

            // 温和更新色彩指纹（慢速自适应缓慢光影变化，绝不被瞬间闯入者污染）
            if let cSig = cand.colorSignature {
                if let existing = track.colorSignature {
                    track.colorSignature = existing.blended(with: cSig, alpha: isLocked ? 0.08 : 0.16)
                } else {
                    track.colorSignature = cSig
                }
                track.needsSignatureCapture = false
            }

            // 同步更新 DINOv2 双原型视觉指纹（anchorEmbedding 永不覆盖，adaptiveEmbedding 慢速适应转身与光照）
            if let cEmb = cand.visualEmbedding {
                if track.anchorEmbedding == nil {
                    track.anchorEmbedding = cEmb
                    track.adaptiveEmbedding = cEmb
                } else if let existingAdapt = track.adaptiveEmbedding {
                    // 仅在外观高度可信（非刚遮挡恢复边界）时才温和更新自适应原型
                    let alpha: Float = isLocked ? 0.06 : 0.12
                    track.adaptiveEmbedding = existingAdapt.blended(with: cEmb, alpha: alpha)
                } else {
                    track.adaptiveEmbedding = cEmb
                }
                track.needsEmbeddingCapture = false
            }

            // 变焦稳定后重新绑定锁定尺寸参考
            if isLocked && track.lockedSize == nil && timestamp >= zoomTransitionUntil {
                track.lockedSize = track.boundingBox.size
            }

            // 若锁定目标曾处于遮挡等待，现已成功重接：标记恢复并要求重播光流
            if track.isOccluded {
                track.isOccluded = false
                if track.id == primaryTrackID {
                    activeTrackingSeedID = nil
                }
            }

            // 时序类别加权投票（锁定目标已绑死语义类别时不轻易改名）
            if !(isLocked && track.lockedClass != nil) {
                for key in Array(track.classVotes.keys) {
                    track.classVotes[key] = (track.classVotes[key] ?? 0) * 0.78
                }
                let voteWeight = Double(cand.confidence) * (cand.kind == .face ? 1.6 : 1.0)
                track.classVotes[cand.rawClass, default: 0] += voteWeight
                track.labelByClass[cand.rawClass] = cand.label

                if let winner = track.classVotes.max(by: { $0.value < $1.value }) {
                    track.rawClass = winner.key
                    if let winLabel = track.labelByClass[winner.key] {
                        track.displayLabel = winLabel
                    }
                }
                if cand.kind == .face {
                    track.kind = .face
                    track.displayLabel = cand.label
                } else if track.kind == .manualBox && cand.kind != .foregroundSubject {
                    track.displayLabel = cand.label
                    track.isBackgroundFurniture = false
                    if isLocked && track.lockedClass == nil {
                        track.lockedClass = cand.rawClass
                        track.lockedKind = cand.kind
                    }
                }
            }

            track.confidence = track.confidence * 0.4 + cand.confidence * 0.6
            track.hitStreak = min(30, track.hitStreak + 1)
            track.lastSeenTime = timestamp
            tracks[pair.trackIdx] = track
        }

        // 未匹配的锁定轨迹：仅手动锁定目标允许进入遮挡原地等待状态（自动轻提示绝不在空气上盲漂！）
        for ti in tracks.indices where !matchedTrackIndices.contains(ti) {
            let isLocked = (tracks[ti].id == userLockedTrackID)
            if isLocked && (timestamp - tracks[ti].lastSeenTime) > 0.55 {
                tracks[ti].isOccluded = true
            }
        }

        // 未匹配的新检测创建新 Track（需要连续 2 拍确认才生效，杜绝单帧幻觉）
        for (ci, cand) in candidates.enumerated() where !matchedCandIndices.contains(ci) {
            let relX = cand.boundingBox.width > 0.001
                ? max(0.1, min(0.9, (cand.anchor.x - cand.boundingBox.minX) / cand.boundingBox.width))
                : 0.5
            let relY = cand.boundingBox.height > 0.001
                ? max(0.1, min(0.9, (cand.anchor.y - cand.boundingBox.minY) / cand.boundingBox.height))
                : 0.5
            let id = nextTrackID
            nextTrackID += 1
            let initialHits = (cand.kind == .face && cand.confidence >= 0.78) ? 2 : 1
            let newTrack = Track(
                id: id,
                boundingBox: cand.boundingBox,
                anchorOffset: CGPoint(x: relX, y: relY),
                rawClass: cand.rawClass,
                displayLabel: cand.label,
                kind: cand.kind,
                confidence: cand.confidence,
                isBackgroundFurniture: cand.isBackgroundFurniture,
                hitStreak: initialHits,
                firstSeenTime: timestamp,
                lastSeenTime: timestamp,
                classVotes: [cand.rawClass: Double(cand.confidence)],
                labelByClass: [cand.rawClass: cand.label],
                velocity: .zero,
                colorSignature: cand.colorSignature,
                anchorEmbedding: cand.visualEmbedding,
                adaptiveEmbedding: cand.visualEmbedding,
                lockedSize: nil,
                lockedClass: nil,
                lockedKind: nil,
                isOccluded: false,
                needsSignatureCapture: false,
                needsEmbeddingCapture: (cand.visualEmbedding == nil),
                needsMaskRefinement: false
            )
            tracks.append(newTrack)
        }

        // 清理过期轨迹：
        // - 用户手动锁定的目标【永不因超时或遮挡而自动解锁】，原地等待直到遮挡离开或用户手动取消/双击新目标！
        // - 自动轻提示模式：目标消失 0.48s 或离开画面即干脆释放，彻底杜绝空框在空气里漂移。
        tracks.removeAll { track in
            if track.id == userLockedTrackID {
                return false
            }
            let maxAge: CFTimeInterval = (track.id == primaryTrackID) ? 0.48 : 0.45
            let offScreen = track.boundingBox.maxX < 0.03 || track.boundingBox.minX > 0.97
                || track.boundingBox.maxY < 0.03 || track.boundingBox.minY > 0.97
            return (timestamp - track.lastSeenTime) > maxAge || offScreen
        }

        selectConservativePrimaryTrack()
    }

    /// 高频帧步进：融合修正符号后的陀螺仪运镜补偿 + 高优先级硬件光流 + 零滞后 One-Euro 自适应滤波
    func stepHighFrequency(
        timestamp: CFTimeInterval,
        opticalFlowScreenBox: CGRect?,
        opticalFlowSignature: ColorSignature?,
        motion: MotionSnapshot,
        zoomFactor: CGFloat
    ) -> (primary: TrackedSubjectState?, needsOpticalFlowReseedBox: CGRect?, invalidateOpticalFlow: Bool) {
        let dt = lastPredictTime > 0 ? max(0.0, min(0.08, timestamp - lastPredictTime)) : 0.0
        lastPredictTime = timestamp

        // 1. 计算陀螺仪运镜引起的屏幕空间位移预测 (Δu, Δv)（右手定则精确校准：
        //    yawRate > 0 镜头左转 -> 画面物体右移 dx > 0；
        //    pitchRate > 0 镜头下压 -> 画面物体上移 dy < 0，必须取负号！）
        let zoom = max(0.5, Double(zoomFactor))
        let fovX = 0.64 / zoom
        let fovY = 1.18 / zoom
        let gyroDX = CGFloat(max(-0.07, min(0.07, (motion.yawRate * dt / fovX) * 0.72)))
        let gyroDY = -CGFloat(max(-0.07, min(0.07, (motion.pitchRate * dt / fovY) * 0.72)))

        // 2. 更新当前主目标位置
        guard let pid = primaryTrackID, let idx = tracks.firstIndex(where: { $0.id == pid }) else {
            resetFilters()
            activeTrackingSeedID = nil
            consecutiveColorMismatchCount = 0
            return (nil, nil, false)
        }

        var track = tracks[idx]
        let isUserLocked = (track.id == userLockedTrackID)
        var predictedBox = track.boundingBox.offsetBy(dx: gyroDX, dy: gyroDY)
        predictedBox = Self.clampRectToScreen(predictedBox)
        var shouldInvalidateFlow = false

        let isZoomTransition = timestamp < zoomTransitionUntil
        if isZoomTransition {
            // 变焦/切换镜头瞬间冻结光流外推，避免倍率变化引起框飞出屏幕
            track.boundingBox = Self.clampRectToScreen(track.boundingBox)
            shouldInvalidateFlow = true
        } else if track.isOccluded && isUserLocked {
            // 手动锁定遮挡等待期：仅靠精准方向陀螺仪补偿手持微动，绝不被遮挡物带跑
            track.boundingBox = predictedBox
            shouldInvalidateFlow = true
        } else if let flowBox = opticalFlowScreenBox, activeTrackingSeedID == pid {
            let flowJump = hypot(flowBox.midX - predictedBox.midX, flowBox.midY - predictedBox.midY)
            let refArea = max(0.0005, track.boundingBox.width * track.boundingBox.height)
            let flowArea = max(0.0005, flowBox.width * flowBox.height)
            let areaRatio = flowArea / refArea

            // 仅对手动锁定目标启用色彩防劫持，且需连续 2 帧严重突变才触发遮挡等待，避免曝光微变误杀光流
            var colorOK = true
            if isUserLocked, let refSig = track.colorSignature, let flowSig = opticalFlowSignature {
                let sim = refSig.similarity(to: flowSig)
                if sim < 0.44 {
                    consecutiveColorMismatchCount += 1
                    if consecutiveColorMismatchCount >= 2 {
                        colorOK = false
                    }
                } else {
                    consecutiveColorMismatchCount = 0
                }
            } else {
                consecutiveColorMismatchCount = 0
            }

            // 放宽快速运镜单帧位移容忍度（0.115），高权重信任硬件像素光流，彻底消除滞后与脱靶
            if flowJump < 0.115 && areaRatio >= 0.55 && areaRatio <= 1.75 && colorOK {
                let fusedCenter = CGPoint(
                    x: flowBox.midX * 0.88 + predictedBox.midX * 0.12,
                    y: flowBox.midY * 0.88 + predictedBox.midY * 0.12
                )
                let fusedW = track.boundingBox.width * 0.86 + flowBox.width * 0.14
                let fusedH = track.boundingBox.height * 0.86 + flowBox.height * 0.14
                track.boundingBox = Self.clampRectToScreen(
                    CGRect(
                        x: fusedCenter.x - fusedW * 0.5,
                        y: fusedCenter.y - fusedH * 0.5,
                        width: fusedW,
                        height: fusedH
                    )
                )
            } else {
                // 光流被运动边缘或闯入物体拉偏 -> 改用陀螺仪预测并重置光流
                track.boundingBox = predictedBox
                if !colorOK && isUserLocked {
                    track.isOccluded = true
                    shouldInvalidateFlow = true
                }
            }
        } else {
            track.boundingBox = predictedBox
        }

        tracks[idx] = track

        // 3. 若主目标刚切换（且未处于遮挡等待），通知 VisionAnalyzer 重新播种光流
        var reseedBox: CGRect? = nil
        if !track.isOccluded && activeTrackingSeedID != pid {
            activeTrackingSeedID = pid
            reseedBox = track.boundingBox
        }

        // 4. One-Euro 自适应滤波 + 静止微抖死区
        let rawAnchor = track.anchor
        let rawBox = track.boundingBox

        if filteredTrackID != pid {
            seedFilters(box: rawBox, anchor: rawAnchor, trackID: pid, timestamp: timestamp)
            let state = makeOutput(for: track, filteredBox: rawBox, filteredAnchor: rawAnchor)
            return (state, reseedBox, shouldInvalidateFlow)
        }

        let deadzone: CGFloat = anchorDeadzone
        let targetAnchor: CGPoint
        if let prevA = lastFilteredAnchor,
           hypot(rawAnchor.x - prevA.x, rawAnchor.y - prevA.y) < deadzone {
            targetAnchor = prevA
        } else {
            targetAnchor = rawAnchor
        }

        let smoothAnchor = CGPoint(
            x: CGFloat(fx.filter(Double(targetAnchor.x), timestamp: timestamp)),
            y: CGFloat(fy.filter(Double(targetAnchor.y), timestamp: timestamp))
        )

        let boxDelta: CGFloat
        if let prevB = lastFilteredBox {
            boxDelta = max(
                abs(rawBox.minX - prevB.minX),
                abs(rawBox.minY - prevB.minY),
                abs(rawBox.width - prevB.width),
                abs(rawBox.height - prevB.height)
            )
        } else {
            boxDelta = 1.0
        }
        let targetBox = (boxDelta < 0.0038 && lastFilteredBox != nil) ? lastFilteredBox! : rawBox

        let smoothBox = CGRect(
            x: CGFloat(fBoxX.filter(Double(targetBox.minX), timestamp: timestamp)),
            y: CGFloat(fBoxY.filter(Double(targetBox.minY), timestamp: timestamp)),
            width: max(0.03, CGFloat(fBoxW.filter(Double(targetBox.width), timestamp: timestamp))),
            height: max(0.03, CGFloat(fBoxH.filter(Double(targetBox.height), timestamp: timestamp)))
        )

        lastFilteredAnchor = smoothAnchor
        lastFilteredBox = smoothBox

        let state = makeOutput(for: track, filteredBox: smoothBox, filteredAnchor: smoothAnchor)
        return (state, reseedBox, shouldInvalidateFlow)
    }

    // MARK: - 身份四重校验（类别 + 尺寸比例 + 色彩指纹 + DINOv2 神经外观余弦相似度）

    private func isCandidateCompatible(
        _ cand: DetectionCandidate,
        with track: Track,
        isLocked: Bool,
        isPrimary: Bool,
        isZoomTransition: Bool = false
    ) -> Bool {
        // 1. 语义类别护栏（防止移动的路人/手夺舍正在追踪的静物或另一位主体的框）
        if isLocked || isPrimary {
            let expectedKind = track.lockedKind ?? track.kind
            let expectedClass = track.lockedClass ?? ((track.rawClass == "manual_lock" || track.rawClass == "foreground_subject") ? nil : track.rawClass)

            if expectedKind == .face && cand.kind != .face {
                return false
            }
            if let expClass = expectedClass,
               cand.rawClass != "foreground_subject",
               cand.rawClass != "manual_lock" {
                let bothHuman = (expClass == "person" || expClass == "face_portrait")
                    && (cand.rawClass == "person" || cand.rawClass == "face_portrait")
                if !bothHuman && cand.rawClass != expClass {
                    return false
                }
            }
        }

        // 2. 尺寸面积比例护栏（变焦过渡期自动放宽，常规拍摄严格防大框吃小框）
        if !isZoomTransition {
            let refSize = (isLocked ? track.lockedSize : nil) ?? track.boundingBox.size
            let refArea = max(0.0005, refSize.width * refSize.height)
            let candArea = max(0.0005, cand.boundingBox.width * cand.boundingBox.height)
            let areaRatio = candArea / refArea
            if isLocked {
                if areaRatio < 0.40 || areaRatio > 2.40 { return false }
            } else if isPrimary {
                if areaRatio < 0.34 || areaRatio > 2.65 { return false }
            }
        }

        // 3. DINOv2 神经视觉 Re-ID 防火墙（最高优先级外观身份裁判，免疫逆光/阴暗色差误判）
        if let candEmb = cand.visualEmbedding, let embSim = track.embeddingSimilarity(to: candEmb) {
            if isLocked {
                let minNeuralSim = track.isOccluded ? 0.64 : 0.53
                if embSim < minNeuralSim { return false }
                // 神经外观高度吻合时，直接放行（免受逆光/白平衡突变导致颜色直方图误杀）
                if embSim >= 0.74 { return true }
            } else if isPrimary {
                if embSim < 0.47 { return false }
                if embSim >= 0.72 { return true }
            }
        }

        // 4. 像素色彩指纹护栏（清凉轨无 DINOv2 或中等相似度时的补充屏障）
        if let refSig = track.colorSignature, let candSig = cand.colorSignature {
            let sim = refSig.similarity(to: candSig)
            if isLocked {
                let minSim = track.isOccluded ? 0.64 : 0.58
                if sim < minSim { return false }
            } else if isPrimary {
                if sim < 0.52 { return false }
            }
        }

        return true
    }

    // MARK: - 双轨选举：手动死锁绝对优先 + 自动轻提示中央聚焦

    private func selectConservativePrimaryTrack() {
        // 1. 用户双击手锁拥有绝对最高优先级（死跟不放，永不被抢）
        if let lockedID = userLockedTrackID, tracks.contains(where: { $0.id == lockedID }) {
            primaryTrackID = lockedID
            return
        }

        // 2. 自动轻提示模式：严格过滤背景大件家具，只在画面中央区域选择高置信度真实主体
        let confirmed = tracks.filter { t in
            guard t.hitStreak >= 2, !t.isBackgroundFurniture else { return false }
            let area = t.boundingBox.width * t.boundingBox.height
            if area > 0.68 { return false }
            return true
        }
        guard !confirmed.isEmpty else {
            primaryTrackID = nil
            return
        }

        func centerFocusScore(_ t: Track) -> Double {
            let a = t.anchor
            let dist = hypot(Double(a.x - 0.5), Double(a.y - 0.5))
            // 画面中央强聚焦：越靠近画面中心权重越高，边缘杂物大幅压低
            let centerW = max(0.08, 1.0 - dist * 1.95)
            let area = Double(t.boundingBox.width * t.boundingBox.height)
            let areaW = (area <= 0.45) ? (0.45 + area * 1.15) : max(0.25, 1.0 - (area - 0.45) * 1.2)
            let kindW: Double
            switch t.kind {
            case .face: kindW = 1.75
            case .human: kindW = 1.32
            case .animal: kindW = 1.48
            case .yoloObject: kindW = 1.15
            case .foregroundSubject: kindW = 1.18
            case .manualBox: kindW = 2.0
            }
            // 对高速掠过的移动物体降权，避免自动轻提示被路过行人带偏
            let motionPenalty: Double = (t.speed > 0.35) ? 0.35 : ((t.speed > 0.18) ? 0.72 : 1.0)
            let nearEdge = a.x < 0.14 || a.x > 0.86 || a.y < 0.14 || a.y > 0.86
            let edgePenalty: Double = nearEdge ? 0.35 : 1.0
            return Double(t.confidence) * centerW * areaW * kindW * motionPenalty * edgePenalty
        }

        guard let best = confirmed.max(by: { centerFocusScore($0) < centerFocusScore($1) }) else {
            primaryTrackID = nil
            return
        }

        // 若当前已有自动提示目标：
        // - 若它仍靠近画面中心且未被明显更居中的新主体超越，则稳住不抖；
        // - 若用户已把镜头移开（旧目标距中心 > 0.34），或新目标明显更居中（得分 > 旧目标 1.25×），立刻干脆切换！
        if let currentID = primaryTrackID,
           let current = confirmed.first(where: { $0.id == currentID }) {
            let currDist = hypot(Double(current.anchor.x - 0.5), Double(current.anchor.y - 0.5))
            let bestDist = hypot(Double(best.anchor.x - 0.5), Double(best.anchor.y - 0.5))
            if currDist <= 0.34 {
                let currScore = centerFocusScore(current)
                let bestScore = centerFocusScore(best)
                if best.id == current.id || !(bestDist < 0.24 && bestScore > currScore * 1.25) {
                    return
                }
            }
        }

        // 自动轻提示只提示有效中心区内的主体，避免角落杂物冒出框
        let bestDist = hypot(Double(best.anchor.x - 0.5), Double(best.anchor.y - 0.5))
        primaryTrackID = (bestDist <= 0.40) ? best.id : nil
    }

    private func seedFilters(box: CGRect, anchor: CGPoint, trackID: Int, timestamp: CFTimeInterval) {
        fx.seed(Double(anchor.x), timestamp: timestamp)
        fy.seed(Double(anchor.y), timestamp: timestamp)
        fBoxX.seed(Double(box.minX), timestamp: timestamp)
        fBoxY.seed(Double(box.minY), timestamp: timestamp)
        fBoxW.seed(Double(box.width), timestamp: timestamp)
        fBoxH.seed(Double(box.height), timestamp: timestamp)
        lastFilteredAnchor = anchor
        lastFilteredBox = box
        filteredTrackID = trackID
    }

    private func makeOutput(
        for track: Track,
        filteredBox: CGRect,
        filteredAnchor: CGPoint
    ) -> TrackedSubjectState {
        let displayLabel: String
        if track.id == userLockedTrackID && track.isOccluded {
            displayLabel = LocalizationManager.shared.t(
                "\(track.displayLabel) · 等待重现",
                en: "\(track.displayLabel) · Holding",
                ja: "\(track.displayLabel) · 待機中"
            )
        } else {
            displayLabel = track.displayLabel
        }
        return TrackedSubjectState(
            trackID: track.id,
            boundingBox: filteredBox,
            anchor: filteredAnchor,
            label: displayLabel,
            rawClass: track.rawClass,
            kind: track.kind,
            confidence: track.confidence,
            isUserLocked: track.id == userLockedTrackID,
            isConfirmed: track.hitStreak >= 2 || track.id == userLockedTrackID
        )
    }

    private static func iou(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let inter = a.intersection(b)
        if inter.isNull { return 0 }
        let interArea = inter.width * inter.height
        let unionArea = a.width * a.height + b.width * b.height - interArea
        return unionArea > 0 ? interArea / unionArea : 0
    }

    private static func lerpRect(_ a: CGRect, _ b: CGRect, t: CGFloat) -> CGRect {
        CGRect(
            x: a.origin.x + (b.origin.x - a.origin.x) * t,
            y: a.origin.y + (b.origin.y - a.origin.y) * t,
            width: a.size.width + (b.size.width - a.size.width) * t,
            height: a.size.height + (b.size.height - a.size.height) * t
        )
    }

    private static func clampRectToScreen(_ r: CGRect) -> CGRect {
        let w = max(0.03, min(1.0, r.width))
        let h = max(0.03, min(1.0, r.height))
        let x = max(0.0, min(1.0 - w, r.origin.x))
        let y = max(0.0, min(1.0 - h, r.origin.y))
        return CGRect(x: x, y: y, width: w, height: h)
    }
}
