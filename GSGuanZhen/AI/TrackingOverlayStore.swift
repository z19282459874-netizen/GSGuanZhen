import CoreGraphics
import Foundation
import SwiftUI

/// 高频 30-60fps 取景覆盖层独立状态仓库（与 CameraManager 主控制状态彻底解耦）
/// 仅驱动 CompositionOverlayView 与实时直方图轻量重绘，杜绝整页 SwiftUI 树重建卡顿
final class TrackingOverlayStore: ObservableObject {
    @Published var subjectRect: CGRect? = nil
    @Published var subjectAnchor: CGPoint? = nil
    @Published var targetAnchor: CGPoint? = nil
    @Published var framingBox: CGRect? = nil
    @Published var horizon: HorizonStatus = .neutral
    @Published var isOptimal: Bool = false
    @Published var isTargetLocked: Bool = false
    @Published var lockedTargetLabel: String? = nil
    @Published var spiralOrientation: SpiralOrientation = .topRight
    @Published var gazeDirection: GazeDirection = .none
    @Published var clutterEdges: [ClutterEdge] = []
    @Published var portraitPose: PortraitPoseGuidance = .inactive
    @Published var activeOverlayGeometry: MasterOverlayGeometry = MasterPhotographyLibrary.defaultMaster.overlayGeometry
    @Published var appliedRule: CompositionRule = .goldenSpiral
    @Published var histogramBins: [Double] = [Double](repeating: 0.1, count: 32)
    @Published var autoShutterProgress: Double = 0.0 // 0.0 ~ 1.0（构图完美自动快门 0.6s 充能环）
    @Published var yoloCandidates: [DetectedObject] = []

    /// 精确屏幕像素映射闭包（由 AVCaptureVideoPreviewLayer.layerRectConverted 注入）
    var normalizedRectToLayerRect: ((CGRect) -> CGRect)? = nil
    var normalizedPointToLayerPoint: ((CGPoint) -> CGPoint)? = nil

    func reset() {
        subjectRect = nil
        subjectAnchor = nil
        targetAnchor = nil
        framingBox = nil
        isOptimal = false
        isTargetLocked = false
        lockedTargetLabel = nil
        clutterEdges = []
        portraitPose = .inactive
        autoShutterProgress = 0.0
        yoloCandidates = []
    }
}
