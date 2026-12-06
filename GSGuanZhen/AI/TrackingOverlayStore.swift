import CoreGraphics
import Foundation
import SwiftUI
import UIKit

/// 高频取景覆盖层独立状态仓库（v4.3 单次原子刷新架构）：
/// 将全部 17 个几何与直方图状态合并为单次 `objectWillChange.send()` 原子提交，
/// 彻底消除每帧 17 次重复 SwiftUI 视图树失效导致的主线程卡顿。
/// 所有几何坐标（subjectRect / subjectAnchor / targetAnchor / framingBox）统一为屏幕可见归一化坐标系 [0, 1]×[0, 1]。
final class TrackingOverlayStore: ObservableObject {
    var subjectRect: CGRect? = nil
    var subjectAnchor: CGPoint? = nil
    var targetAnchor: CGPoint? = nil
    var framingBox: CGRect? = nil
    var horizon: HorizonStatus = .neutral
    var isOptimal: Bool = false
    var isTargetLocked: Bool = false
    var lockedTargetLabel: String? = nil
    /// 自动或锁定追踪的主体名称（如「人像 · 眼部」「猫咪」「咖啡杯」「前景主体」）
    var subjectLabel: String? = nil
    var spiralOrientation: SpiralOrientation = .topRight
    var gazeDirection: GazeDirection = .none
    var clutterEdges: [ClutterEdge] = []
    var portraitPose: PortraitPoseGuidance = .inactive
    var activeOverlayGeometry: MasterOverlayGeometry = MasterPhotographyLibrary.defaultMaster.overlayGeometry
    var appliedRule: CompositionRule = .goldenSpiral
    var histogramBins: [Double] = [Double](repeating: 0.1, count: 32)
    var autoShutterProgress: Double = 0.0 // 0.0 ~ 1.0（构图完美自动快门 0.6s 充能环）
    var yoloCandidates: [DetectedObject] = []

    /// 线程安全的屏幕可见传感器裁剪框与实时界面方向（由 CameraPreviewView 实时校准，供后台 visionQueue 读取）
    private let viewportLock = NSLock()
    private var _visibleSensorRect: CGRect = CGRect(x: 0.19, y: 0.0, width: 0.62, height: 1.0)
    private var _previewBoundsSize: CGSize = CGSize(width: 393, height: 852)
    private var _interfaceOrientation: UIInterfaceOrientation = .portrait

    var visibleSensorRect: CGRect {
        viewportLock.lock()
        defer { viewportLock.unlock() }
        return _visibleSensorRect
    }

    var previewBoundsSize: CGSize {
        viewportLock.lock()
        defer { viewportLock.unlock() }
        return _previewBoundsSize
    }

    var interfaceOrientation: UIInterfaceOrientation {
        viewportLock.lock()
        defer { viewportLock.unlock() }
        return _interfaceOrientation
    }

    func updateViewport(
        visibleSensorRect: CGRect,
        boundsSize: CGSize,
        interfaceOrientation: UIInterfaceOrientation = .portrait
    ) {
        viewportLock.lock()
        _visibleSensorRect = visibleSensorRect
        if boundsSize.width > 10 && boundsSize.height > 10 {
            _previewBoundsSize = boundsSize
        }
        _interfaceOrientation = interfaceOrientation
        viewportLock.unlock()
    }

    /// 原子更新单帧所有取景叠加状态（仅触发 1 次 SwiftUI 刷新）
    func applyFrameUpdate(
        result: CompositionFeedback,
        yoloCandidates: [DetectedObject],
        autoShutterProgress: Double? = nil
    ) {
        objectWillChange.send()
        self.subjectRect = result.subjectRect
        self.subjectAnchor = result.subjectAnchor
        self.targetAnchor = result.targetAnchor
        self.framingBox = result.framingBox
        self.horizon = result.horizon
        self.isOptimal = result.isOptimal
        self.isTargetLocked = result.isTargetLocked
        self.lockedTargetLabel = result.lockedTargetLabel
        self.subjectLabel = result.subjectLabel
        self.spiralOrientation = result.spiralOrientation
        self.gazeDirection = result.gazeDirection
        self.clutterEdges = result.lighting.clutterEdges
        self.portraitPose = result.portraitPose
        self.activeOverlayGeometry = result.activeMaster.overlayGeometry
        self.appliedRule = result.appliedRule
        self.histogramBins = result.lighting.histogramBins
        self.yoloCandidates = yoloCandidates
        if let progress = autoShutterProgress {
            self.autoShutterProgress = progress
        }
    }

    func updateLockState(isLocked: Bool, label: String?) {
        objectWillChange.send()
        self.isTargetLocked = isLocked
        self.lockedTargetLabel = label
        if let label {
            self.subjectLabel = label
        }
    }

    func updateAutoShutterProgress(_ progress: Double) {
        guard abs(self.autoShutterProgress - progress) > 0.005 else { return }
        objectWillChange.send()
        self.autoShutterProgress = progress
    }

    /// 计算当前画幅（4:3 / 3:2 / 16:9 / 1:1 / 65:24 / 2.39:1）在竖屏/横屏下的真实归一化有效构图框 [0, 1]×[0, 1]
    /// 同时兼容上下遮幅（Letterbox）与左右遮幅（Pillarbox），与成片裁切 1:1 所见即所得！
    static func activeFrameRect(for aspectRatioMode: AspectRatioMode, screenSize: CGSize) -> CGRect {
        guard screenSize.width > 10, screenSize.height > 10 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let isLandscape = screenSize.width > screenSize.height
        guard let ratio = aspectRatioMode.targetRatio(isLandscape: isLandscape) else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let w = screenSize.width
        let h = screenSize.height
        let screenAspect = w / h

        if screenAspect > ratio + 0.005 {
            // 屏幕比目标画幅更宽（如横屏 19.5:9 下拍 16:9 / 3:2 / 1:1）→ 左右优雅遮幅（Pillarbox）
            let frameWidth = min(w, h * ratio)
            let sideBar = max(0, (w - frameWidth) / 2.0)
            return CGRect(
                x: sideBar / w,
                y: 0.0,
                width: max(0.15, frameWidth / w),
                height: 1.0
            )
        } else if screenAspect < ratio - 0.005 {
            // 屏幕比目标画幅更高（如竖屏拍 2.39:1 / 65:24 / 1:1，或横屏拍 2.39:1 / 65:24）→ 上下优雅遮幅（Letterbox）
            let frameHeight = min(h, w / ratio)
            let barHeight = max(0, (h - frameHeight) / 2.0)
            return CGRect(
                x: 0.0,
                y: barHeight / h,
                width: 1.0,
                height: max(0.15, frameHeight / h)
            )
        }
        return CGRect(x: 0, y: 0, width: 1, height: 1)
    }

    func reset() {
        objectWillChange.send()
        subjectRect = nil
        subjectAnchor = nil
        targetAnchor = nil
        framingBox = nil
        isOptimal = false
        isTargetLocked = false
        lockedTargetLabel = nil
        subjectLabel = nil
        clutterEdges = []
        portraitPose = .inactive
        autoShutterProgress = 0.0
        yoloCandidates = []
    }
}
