import CoreGraphics
import Foundation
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

/// 统一送入 ByteTrack 的多引擎候选目标（屏幕可见归一化坐标 [0, 1]×[0, 1]）
struct DetectionCandidate {
    let boundingBox: CGRect
    let anchor: CGPoint
    let label: String
    let rawClass: String
    let kind: TrackedSubjectKind
    let confidence: Float
    let isBackgroundFurniture: Bool
}

/// ByteTrack 风格多目标持久化追踪器 + 60Hz 光流/陀螺仪融合 + One-Euro 自适应滤波
/// 彻底解决：单帧误检闪现、双物体左右横跳、静止抖动、运镜拖尾、标签闪烁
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
        var lastSeenTime: CFTimeInterval
        var classVotes: [String: Double]
        var labelByClass: [String: String]
        var velocity: CGVector // 屏幕空间速度 (units/sec)

        var anchor: CGPoint {
            CGPoint(
                x: max(0, min(1, boundingBox.minX + boundingBox.width * anchorOffset.x)),
                y: max(0, min(1, boundingBox.minY + boundingBox.height * anchorOffset.y))
            )
        }
    }

    private var tracks: [Track] = []
    private var nextTrackID: Int = 1

    private var primaryTrackID: Int? = nil
    private var userLockedTrackID: Int? = nil
    private var pendingChallengerID: Int? = nil
    private var pendingChallengerTicks: Int = 0

    private var lastPredictTime: CFTimeInterval = 0

    // 主追踪目标专属 60Hz One-Euro 滤波器
    private let fx = OneEuroFilter1D(minCutoff: 1.15, beta: 0.095, dCutoff: 1.0)
    private let fy = OneEuroFilter1D(minCutoff: 1.15, beta: 0.095, dCutoff: 1.0)
    private let fBoxX = OneEuroFilter1D(minCutoff: 0.95, beta: 0.075, dCutoff: 1.0)
    private let fBoxY = OneEuroFilter1D(minCutoff: 0.95, beta: 0.075, dCutoff: 1.0)
    private let fBoxW = OneEuroFilter1D(minCutoff: 0.85, beta: 0.06, dCutoff: 1.0)
    private let fBoxH = OneEuroFilter1D(minCutoff: 0.85, beta: 0.06, dCutoff: 1.0)

    private var lastFilteredAnchor: CGPoint? = nil
    private var lastFilteredBox: CGRect? = nil
    private var filteredTrackID: Int? = nil
    private var anchorDeadzone: CGFloat = 0.0028

    /// 供 VisionAnalyzer 检查当前是否需要刷新底层 VNTrackObjectRequest
    private(set) var activeTrackingSeedID: Int? = nil

    func applySensitivity(_ sensitivity: AITrackingSensitivity) {
        fx.updateTuning(minCutoff: sensitivity.minCutoff, beta: sensitivity.beta)
        fy.updateTuning(minCutoff: sensitivity.minCutoff, beta: sensitivity.beta)
        fBoxX.updateTuning(minCutoff: sensitivity.minCutoff * 0.82, beta: sensitivity.beta * 0.8)
        fBoxY.updateTuning(minCutoff: sensitivity.minCutoff * 0.82, beta: sensitivity.beta * 0.8)
        fBoxW.updateTuning(minCutoff: sensitivity.minCutoff * 0.74, beta: sensitivity.beta * 0.65)
        fBoxH.updateTuning(minCutoff: sensitivity.minCutoff * 0.74, beta: sensitivity.beta * 0.65)
        anchorDeadzone = CGFloat(sensitivity.anchorDeadzone)
    }

    func reset() {
        tracks.removeAll()
        primaryTrackID = nil
        userLockedTrackID = nil
        pendingChallengerID = nil
        pendingChallengerTicks = 0
        lastPredictTime = 0
        activeTrackingSeedID = nil
        resetFilters()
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

    /// 轻点屏幕（屏幕可见归一化坐标 [0,1]×[0,1]）即时死锁对应目标或新建精密锁框
    @discardableResult
    func lockAtScreenPoint(_ point: CGPoint, timestamp: CFTimeInterval) -> TrackedSubjectState? {
        // 1. 优先命中已有追踪框（面积最小/最贴合优先）
        let hits = tracks
            .filter { $0.boundingBox.insetBy(dx: -0.045, dy: -0.045).contains(point) }
            .sorted { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) }

        if let hit = hits.first {
            userLockedTrackID = hit.id
            primaryTrackID = hit.id
            pendingChallengerID = nil
            pendingChallengerTicks = 0
            activeTrackingSeedID = nil // 强制重新锚定光流
            seedFilters(box: hit.boundingBox, anchor: hit.anchor, trackID: hit.id, timestamp: timestamp)
            return makeOutput(for: hit, filteredBox: hit.boundingBox, filteredAnchor: hit.anchor)
        }

        // 2. 若点击处暂无检测框，以点击点为中心创建 18%×18% 精密手动光流锁框
        let boxSize: CGFloat = 0.18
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
            lastSeenTime: timestamp,
            classVotes: ["manual_lock": 3.0],
            labelByClass: ["manual_lock": manualLabel],
            velocity: .zero
        )
        tracks.append(track)
        userLockedTrackID = id
        primaryTrackID = id
        pendingChallengerID = nil
        pendingChallengerTicks = 0
        activeTrackingSeedID = nil
        seedFilters(box: manualRect, anchor: track.anchor, trackID: id, timestamp: timestamp)
        return makeOutput(for: track, filteredBox: manualRect, filteredAnchor: track.anchor)
    }

    func unlock() {
        if let lockedID = userLockedTrackID {
            tracks.removeAll { $0.id == lockedID && $0.kind == .manualBox }
        }
        userLockedTrackID = nil
        pendingChallengerID = nil
        pendingChallengerTicks = 0
        activeTrackingSeedID = nil
    }

    /// 中频检测节拍（~4–5.5fps）：执行 ByteTrack 关联、时序类别投票与强粘滞主目标选举
    func updateDetections(
        _ candidates: [DetectionCandidate],
        timestamp: CFTimeInterval
    ) {
        var matchedTrackIndices = Set<Int>()
        var matchedCandIndices = Set<Int>()

        // 构建所有有效 (track, candidate) 匹配对并按关联度降序贪心匹配
        struct MatchPair {
            let trackIdx: Int
            let candIdx: Int
            let score: Double
        }
        var pairs: [MatchPair] = []
        for (ti, track) in tracks.enumerated() {
            let tCenter = CGPoint(x: track.boundingBox.midX, y: track.boundingBox.midY)
            for (ci, cand) in candidates.enumerated() {
                let iouVal = Double(Self.iou(track.boundingBox, cand.boundingBox))
                let cCenter = CGPoint(x: cand.boundingBox.midX, y: cand.boundingBox.midY)
                let dist = Double(hypot(tCenter.x - cCenter.x, tCenter.y - cCenter.y))
                guard iouVal >= 0.14 || dist <= 0.16 else { continue }

                let distScore = max(0.0, 1.0 - dist / 0.24)
                let classBonus: Double = (track.rawClass == cand.rawClass || track.kind == cand.kind) ? 0.14 : 0.0
                let score = iouVal * 0.72 + distScore * 0.28 + classBonus
                if score >= 0.26 {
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

            let dt = max(0.05, timestamp - track.lastSeenTime)
            let prevCenter = CGPoint(x: track.boundingBox.midX, y: track.boundingBox.midY)
            let nextCenter = CGPoint(x: cand.boundingBox.midX, y: cand.boundingBox.midY)
            track.velocity = CGVector(
                dx: (nextCenter.x - prevCenter.x) / dt,
                dy: (nextCenter.y - prevCenter.y) / dt
            )

            // 温和融合边界框，避免单帧抖动框引发视觉跳动
            let blend: CGFloat = (track.kind == .manualBox) ? 0.35 : 0.62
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

            // 时序类别加权投票（防止单帧类别在杯子/花瓶之间闪烁）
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
                // 手动锁定的区域若稳定匹配到真实语义物体，升级显示其准确名称
                track.displayLabel = cand.label
                track.isBackgroundFurniture = false
            }

            track.confidence = track.confidence * 0.4 + cand.confidence * 0.6
            track.hitStreak = min(30, track.hitStreak + 1)
            track.lastSeenTime = timestamp
            tracks[pair.trackIdx] = track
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
            let initialHits = (cand.kind == .face && cand.confidence >= 0.72) ? 2 : 1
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
                lastSeenTime: timestamp,
                classVotes: [cand.rawClass: Double(cand.confidence)],
                labelByClass: [cand.rawClass: cand.label],
                velocity: .zero
            )
            tracks.append(newTrack)
        }

        // 清理过期轨迹（自动轨迹滑行保留 0.75s，用户手动死锁保留 1.25s）
        tracks.removeAll { track in
            let maxAge: CFTimeInterval = (track.id == userLockedTrackID) ? 1.25 : 0.75
            let offScreen = track.boundingBox.maxX < 0.02 || track.boundingBox.minX > 0.98
                || track.boundingBox.maxY < 0.02 || track.boundingBox.minY > 0.98
            return (timestamp - track.lastSeenTime) > maxAge || offScreen
        }

        if let lockedID = userLockedTrackID, !tracks.contains(where: { $0.id == lockedID }) {
            userLockedTrackID = nil
        }

        selectStickyPrimaryTrack()
    }

    /// 高频 60fps 帧步进：融合陀螺仪运镜补偿 + 硬件光流测量 + One-Euro 滤波，输出零抖动丝滑主目标
    func stepHighFrequency(
        timestamp: CFTimeInterval,
        opticalFlowScreenBox: CGRect?,
        motion: MotionSnapshot,
        zoomFactor: CGFloat
    ) -> (primary: TrackedSubjectState?, needsOpticalFlowReseedBox: CGRect?) {
        let dt = lastPredictTime > 0 ? max(0.0, min(0.08, timestamp - lastPredictTime)) : 0.0
        lastPredictTime = timestamp

        // 1. 计算陀螺仪运镜引起的屏幕空间位移预测 (Δu, Δv)
        let zoom = max(0.5, Double(zoomFactor))
        let fovX = 0.64 / zoom // 竖屏 19.5:9 裁剪后水平视场角（弧度）
        let fovY = 1.18 / zoom // 竖屏 19.5:9 垂直视场角（弧度）
        let gyroDX = CGFloat(max(-0.06, min(0.06, (motion.yawRate * dt / fovX) * 0.78)))
        let gyroDY = CGFloat(max(-0.06, min(0.06, (motion.pitchRate * dt / fovY) * 0.78)))

        // 2. 更新当前主目标的 60fps 位置
        guard let pid = primaryTrackID, let idx = tracks.firstIndex(where: { $0.id == pid }) else {
            resetFilters()
            activeTrackingSeedID = nil
            return (nil, nil)
        }

        var track = tracks[idx]
        var predictedBox = track.boundingBox.offsetBy(dx: gyroDX, dy: gyroDY)
        predictedBox = Self.clampRectToScreen(predictedBox)

        if let flowBox = opticalFlowScreenBox, activeTrackingSeedID == pid {
            // 交叉校验：如果光流突变远超陀螺仪运镜物理极限（> 0.085），视为光流漂移噪点直接拒收！
            let flowJump = hypot(flowBox.midX - predictedBox.midX, flowBox.midY - predictedBox.midY)
            if flowJump < 0.085 {
                // 融合光流精确贴合与陀螺仪预测，尺寸保持稳定避免呼吸缩放
                let fusedCenter = CGPoint(
                    x: flowBox.midX * 0.82 + predictedBox.midX * 0.18,
                    y: flowBox.midY * 0.82 + predictedBox.midY * 0.18
                )
                let fusedW = track.boundingBox.width * 0.80 + flowBox.width * 0.20
                let fusedH = track.boundingBox.height * 0.80 + flowBox.height * 0.20
                track.boundingBox = Self.clampRectToScreen(
                    CGRect(
                        x: fusedCenter.x - fusedW * 0.5,
                        y: fusedCenter.y - fusedH * 0.5,
                        width: fusedW,
                        height: fusedH
                    )
                )
            } else {
                track.boundingBox = predictedBox
            }
        } else {
            track.boundingBox = predictedBox
        }

        tracks[idx] = track

        // 3. 若主目标刚切换，通知 VisionAnalyzer 重建干净的 VNSequenceRequestHandler 并重新播种光流
        var reseedBox: CGRect? = nil
        if activeTrackingSeedID != pid {
            activeTrackingSeedID = pid
            reseedBox = track.boundingBox
        }

        // 4. 60Hz One-Euro 自适应滤波 + 静止微抖死区（静止时如三脚架般锁死，移动时丝滑无滞后）
        let rawAnchor = track.anchor
        let rawBox = track.boundingBox

        if filteredTrackID != pid {
            seedFilters(box: rawBox, anchor: rawAnchor, trackID: pid, timestamp: timestamp)
            let state = makeOutput(for: track, filteredBox: rawBox, filteredAnchor: rawAnchor)
            return (state, reseedBox)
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
        return (state, reseedBox)
    }

    // MARK: - 强粘滞主目标选举

    private func selectStickyPrimaryTrack() {
        // 用户手锁最高优先级
        if let lockedID = userLockedTrackID, tracks.contains(where: { $0.id == lockedID }) {
            primaryTrackID = lockedID
            pendingChallengerID = nil
            pendingChallengerTicks = 0
            return
        }

        // 只考虑已确认轨迹（hitStreak >= 2），屏蔽单帧幻觉
        let confirmed = tracks.filter { $0.hitStreak >= 2 }
        guard !confirmed.isEmpty else {
            // 若原主目标还在滑行期内，保持不丢
            if let pid = primaryTrackID, tracks.contains(where: { $0.id == pid }) {
                return
            }
            primaryTrackID = nil
            return
        }

        // 过滤背景大件家具（除非画面里只有家具）
        let nonFurniture = confirmed.filter { !$0.isBackgroundFurniture }
        let pool = nonFurniture.isEmpty ? confirmed : nonFurniture

        func score(_ t: Track, isActive: Bool) -> Double {
            let a = t.anchor
            let dist = hypot(Double(a.x - 0.5), Double(a.y - 0.5))
            let centerW = max(0.20, 1.0 - dist * 1.25)
            let area = Double(t.boundingBox.width * t.boundingBox.height)
            let areaW = (area <= 0.50) ? (0.45 + area * 1.1) : max(0.28, 1.0 - (area - 0.50) * 1.1)
            let kindW: Double
            switch t.kind {
            case .face: kindW = 1.85
            case .human: kindW = 1.45
            case .animal: kindW = 1.50
            case .yoloObject: kindW = t.isBackgroundFurniture ? 0.35 : 1.15
            case .foregroundSubject: kindW = 1.10
            case .manualBox: kindW = 2.0
            }
            let stickiness = isActive ? 1.48 : 1.0
            return Double(t.confidence) * centerW * areaW * kindW * stickiness
        }

        guard let best = pool.max(by: { score($0, isActive: $0.id == primaryTrackID) < score($1, isActive: $1.id == primaryTrackID) }) else {
            primaryTrackID = nil
            return
        }

        guard let currentID = primaryTrackID,
              pool.contains(where: { $0.id == currentID }) else {
            primaryTrackID = best.id
            pendingChallengerID = nil
            pendingChallengerTicks = 0
            return
        }

        if best.id == currentID {
            pendingChallengerID = nil
            pendingChallengerTicks = 0
            return
        }

        // 挑战者必须连续 3 个检测节拍（约 0.55 秒）胜过带 1.48x 粘滞加成的现主目标才允许切换
        if pendingChallengerID == best.id {
            pendingChallengerTicks += 1
            let requiredTicks = (best.kind == .face) ? 2 : 3
            if pendingChallengerTicks >= requiredTicks {
                primaryTrackID = best.id
                pendingChallengerID = nil
                pendingChallengerTicks = 0
            }
        } else {
            pendingChallengerID = best.id
            pendingChallengerTicks = 1
        }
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
        TrackedSubjectState(
            trackID: track.id,
            boundingBox: filteredBox,
            anchor: filteredAnchor,
            label: track.displayLabel,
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
