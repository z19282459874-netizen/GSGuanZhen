import CoreGraphics
import Foundation
import SwiftUI

/// 高频 30-60fps 取景覆盖层独立状态仓库（与 CameraManager 主控制状态彻底解耦）
/// 仅驱动 CompositionOverlayView 与实时直方图轻量重绘，杜绝整页 SwiftUI 树重建卡顿
/// v4.1：所有几何坐标（subjectRect / subjectAnchor / targetAnchor / framingBox）已统一为屏幕可见归一化坐标系 [0, 1]×[0, 1]
final class TrackingOverlayStore: ObservableObject {
    @Published var subjectRect: CGRect? = nil
    @Published var subjectAnchor: CGPoint? = nil
    @Published var targetAnchor: CGPoint? = nil
    @Published var framingBox: CGRect? = nil
    @Published var horizon: HorizonStatus = .neutral
    @Published var isOptimal: Bool = false
    @Published var isTargetLocked: Bool = false
    @Published var lockedTargetLabel: String? = nil
    /// 自动或锁定追踪的主体名称（如「人像 · 眼部」「猫咪」「咖啡杯」「前景主体」）
    @Published var subjectLabel: String? = nil
    @Published var spiralOrientation: SpiralOrientation = .topRight
    @Published var gazeDirection: GazeDirection = .none
    @Published var clutterEdges: [ClutterEdge] = []
    @Published var portraitPose: PortraitPoseGuidance = .inactive
    @Published var activeOverlayGeometry: MasterOverlayGeometry = MasterPhotographyLibrary.defaultMaster.overlayGeometry
    @Published var appliedRule: CompositionRule = .goldenSpiral
    @Published var histogramBins: [Double] = [Double](repeating: 0.1, count: 32)
    @Published var autoShutterProgress: Double = 0.0 // 0.0 ~ 1.0（构图完美自动快门 0.6s 充能环）
    @Published var yoloCandidates: [DetectedObject] = []

    /// 线程安全的屏幕可见传感器裁剪框（由 CameraPreviewView 实时校准，供后台 visionQueue 读取）
    private let viewportLock = NSLock()
    private var _visibleSensorRect: CGRect = CGRect(x: 0.19, y: 0.0, width: 0.62, height: 1.0)
    private var _previewBoundsSize: CGSize = CGSize(width: 393, height: 852)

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

    func updateViewport(visibleSensorRect: CGRect, boundsSize: CGSize) {
        viewportLock.lock()
        _visibleSensorRect = visibleSensorRect
        if boundsSize.width > 10 && boundsSize.height > 10 {
            _previewBoundsSize = boundsSize
        }
        viewportLock.unlock()
    }

    /// 计算当前画幅（4:3 / 3:2 / 16:9 / 1:1 / 65:24 / 2.39:1）在屏幕中的归一化有效构图框 [0, 1]×[0, 1]
    static func activeFrameRect(for aspectRatioMode: AspectRatioMode, screenSize: CGSize) -> CGRect {
        guard let ratio = aspectRatioMode.targetRatio,
              screenSize.width > 10, screenSize.height > 10 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let w = screenSize.width
        let h = screenSize.height
        let frameHeight = min(h, w / ratio)
        let barHeight = max(0, (h - frameHeight) / 2.0)
        return CGRect(
            x: 0,
            y: barHeight / h,
            width: 1.0,
            height: max(0.15, frameHeight / h)
        )
    }

    func reset() {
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
