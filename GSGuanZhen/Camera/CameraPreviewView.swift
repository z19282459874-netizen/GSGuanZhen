import AVFoundation
import AVKit
import SwiftUI
import UIKit

/// SwiftUI 封装的 AVFoundation 实时相机预览层（v4.1 全链路精准可见视野校准）：
/// 1. 自动向 TrackingOverlayStore 注入真实 `visibleSensorRect`（精准消除 .resizeAspectFill 左右 38% 裁切偏差）
/// 2. 支持轻点对焦 + 轻点锁定任意物体（直接输出 1:1 屏幕可见归一化坐标 + 硬件 AF/AE 传感器坐标）
/// 3. 原生接入 iOS 17.2+ AVCaptureEventInteraction（iPhone 16 侧边按钮重按快门 + 旧机型音量键快门）
struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let cameraPosition: AVCaptureDevice.Position
    let overlayStore: TrackingOverlayStore
    var preferredOrientation: UIInterfaceOrientation = .portrait
    var onTapToFocus: ((CGPoint, CGPoint) -> Void)? // (viewPoint, devicePoint) 单击仅对焦
    var onDoubleTapToLockAI: ((CGPoint, CGPoint, CGPoint) -> Void)? // (viewPoint, devicePoint, screenNormalizedPoint) 双击死锁 AI 指引点
    var onLongPressAEAFLock: ((CGPoint, CGPoint) -> Void)? // (viewPoint, devicePoint) 长按仅 AE/AF 锁
    var onHardwareShutter: (() -> Void)?

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = UIColor(red: 0.027, green: 0.063, blue: 0.094, alpha: 1.0)
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.numberOfTapsRequired = 1
        view.addGestureRecognizer(tap)

        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleDoubleTap(_:))
        )
        doubleTap.numberOfTapsRequired = 2
        view.addGestureRecognizer(doubleTap)

        let longPress = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:))
        )
        longPress.minimumPressDuration = 0.45
        view.addGestureRecognizer(longPress)

        // 绑定硬件快门事件（iPhone 16 侧边相机控制按钮重按 + 物理音量键快门）
        if #available(iOS 17.2, *) {
            let interaction = AVCaptureEventInteraction { event in
                if event.phase == .ended {
                    DispatchQueue.main.async {
                        context.coordinator.onHardwareShutter?()
                    }
                }
            }
            view.addInteraction(interaction)
        }

        context.coordinator.attachSessionObserver(for: view, session: session)
        view.onLayoutUpdated = { [weak coordinator = context.coordinator] previewView in
            coordinator?.syncVisibleViewport(for: previewView)
        }
        context.coordinator.syncVisibleViewport(for: view)
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
            context.coordinator.attachSessionObserver(for: uiView, session: session)
        }
        context.coordinator.cameraPosition = cameraPosition
        context.coordinator.overlayStore = overlayStore
        context.coordinator.onTapToFocus = onTapToFocus
        context.coordinator.onDoubleTapToLockAI = onDoubleTapToLockAI
        context.coordinator.onLongPressAEAFLock = onLongPressAEAFLock
        context.coordinator.onHardwareShutter = onHardwareShutter
        context.coordinator.syncVisibleViewport(for: uiView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            cameraPosition: cameraPosition,
            overlayStore: overlayStore,
            onTapToFocus: onTapToFocus,
            onDoubleTapToLockAI: onDoubleTapToLockAI,
            onLongPressAEAFLock: onLongPressAEAFLock,
            onHardwareShutter: onHardwareShutter
        )
    }

    final class Coordinator: NSObject {
        var cameraPosition: AVCaptureDevice.Position
        var overlayStore: TrackingOverlayStore
        var onTapToFocus: ((CGPoint, CGPoint) -> Void)?
        var onDoubleTapToLockAI: ((CGPoint, CGPoint, CGPoint) -> Void)?
        var onLongPressAEAFLock: ((CGPoint, CGPoint) -> Void)?
        var onHardwareShutter: (() -> Void)?
        private var startObserver: NSObjectProtocol?

        init(
            cameraPosition: AVCaptureDevice.Position,
            overlayStore: TrackingOverlayStore,
            onTapToFocus: ((CGPoint, CGPoint) -> Void)?,
            onDoubleTapToLockAI: ((CGPoint, CGPoint, CGPoint) -> Void)?,
            onLongPressAEAFLock: ((CGPoint, CGPoint) -> Void)?,
            onHardwareShutter: (() -> Void)?
        ) {
            self.cameraPosition = cameraPosition
            self.overlayStore = overlayStore
            self.onTapToFocus = onTapToFocus
            self.onDoubleTapToLockAI = onDoubleTapToLockAI
            self.onLongPressAEAFLock = onLongPressAEAFLock
            self.onHardwareShutter = onHardwareShutter
        }

        deinit {
            if let obs = startObserver {
                NotificationCenter.default.removeObserver(obs)
            }
        }

        func attachSessionObserver(for view: PreviewUIView, session: AVCaptureSession) {
            if let obs = startObserver {
                NotificationCenter.default.removeObserver(obs)
            }
            startObserver = NotificationCenter.default.addObserver(
                forName: .AVCaptureSessionDidStartRunning,
                object: session,
                queue: .main
            ) { [weak self, weak view] _ in
                guard let self, let view else { return }
                self.syncVisibleViewport(for: view)
            }
        }

        /// 精确同步系统竖屏/左横屏/右横屏方向至硬件预览层，并计算正向可见视野 visibleSensorRect
        func syncVisibleViewport(for view: PreviewUIView) {
            let bounds = view.bounds
            guard bounds.width > 10, bounds.height > 10 else { return }

            let ifaceOrientation: UIInterfaceOrientation
            if let winOrient = view.window?.windowScene?.interfaceOrientation,
               winOrient != .unknown {
                ifaceOrientation = winOrient
            } else if OrientationController.shared.activeInterfaceOrientation != .unknown {
                ifaceOrientation = OrientationController.shared.activeInterfaceOrientation
            } else {
                ifaceOrientation = (bounds.width > bounds.height) ? .landscapeRight : .portrait
            }

            if let conn = view.previewLayer.connection {
                if #available(iOS 17.0, *) {
                    let angle: CGFloat
                    switch ifaceOrientation {
                    case .landscapeRight: angle = 0
                    case .landscapeLeft: angle = 180
                    case .portraitUpsideDown: angle = 270
                    default: angle = 90
                    }
                    if conn.isVideoRotationAngleSupported(angle), conn.videoRotationAngle != angle {
                        conn.videoRotationAngle = angle
                    }
                } else if conn.isVideoOrientationSupported {
                    let vOrient: AVCaptureVideoOrientation
                    switch ifaceOrientation {
                    case .landscapeRight: vOrient = .landscapeRight
                    case .landscapeLeft: vOrient = .landscapeLeft
                    case .portraitUpsideDown: vOrient = .portraitUpsideDown
                    default: vOrient = .portrait
                    }
                    if conn.videoOrientation != vOrient {
                        conn.videoOrientation = vOrient
                    }
                }
            }

            let pTopLeft = view.previewLayer.captureDevicePointConverted(fromLayerPoint: CGPoint(x: 0, y: 0))
            let pBottomRight = view.previewLayer.captureDevicePointConverted(fromLayerPoint: CGPoint(x: bounds.width, y: bounds.height))

            // 将原生 landscape-right 传感器坐标映射到当前界面正向图像的 UIKit [0,1]×[0,1] 坐标
            func deviceToOriented(_ dp: CGPoint) -> CGPoint {
                switch ifaceOrientation {
                case .landscapeRight:
                    return (cameraPosition == .front)
                        ? CGPoint(x: 1.0 - dp.x, y: dp.y)
                        : CGPoint(x: dp.x, y: dp.y)
                case .landscapeLeft:
                    return (cameraPosition == .front)
                        ? CGPoint(x: dp.x, y: 1.0 - dp.y)
                        : CGPoint(x: 1.0 - dp.x, y: 1.0 - dp.y)
                default:
                    return (cameraPosition == .front)
                        ? CGPoint(x: dp.y, y: dp.x)
                        : CGPoint(x: 1.0 - dp.y, y: dp.x)
                }
            }

            let a = deviceToOriented(pTopLeft)
            let b = deviceToOriented(pBottomRight)
            let minX = max(0, min(1, min(a.x, b.x)))
            let maxX = max(0, min(1, max(a.x, b.x)))
            let minY = max(0, min(1, min(a.y, b.y)))
            let maxY = max(0, min(1, max(a.y, b.y)))
            let w = maxX - minX
            let h = maxY - minY

            if w >= 0.25 && h >= 0.25 {
                overlayStore.updateViewport(
                    visibleSensorRect: CGRect(x: minX, y: minY, width: w, height: h),
                    boundsSize: bounds.size,
                    interfaceOrientation: ifaceOrientation
                )
            } else {
                let isLandscape = bounds.width > bounds.height
                let screenAspect = bounds.width / bounds.height
                let sensorAspect: CGFloat = isLandscape ? (4.0 / 3.0) : (3.0 / 4.0)
                let fallbackRect: CGRect
                if screenAspect < sensorAspect {
                    let visW = screenAspect / sensorAspect
                    fallbackRect = CGRect(x: (1.0 - visW) * 0.5, y: 0, width: visW, height: 1.0)
                } else {
                    let visH = sensorAspect / screenAspect
                    fallbackRect = CGRect(x: 0, y: (1.0 - visH) * 0.5, width: 1.0, height: visH)
                }
                overlayStore.updateViewport(
                    visibleSensorRect: fallbackRect,
                    boundsSize: bounds.size,
                    interfaceOrientation: ifaceOrientation
                )
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? PreviewUIView,
                  view.bounds.width > 10, view.bounds.height > 10 else { return }
            syncVisibleViewport(for: view)
            let viewPoint = gesture.location(in: view)
            let devicePoint = view.previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)
            onTapToFocus?(viewPoint, devicePoint)
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? PreviewUIView,
                  view.bounds.width > 10, view.bounds.height > 10 else { return }
            syncVisibleViewport(for: view)
            let viewPoint = gesture.location(in: view)
            let devicePoint = view.previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)

            // 1:1 屏幕可见归一化坐标（与 ByteTrack / YOLO / 前景抠图坐标系严格同一空间）
            let normalizedScreen = CGPoint(
                x: max(0, min(1, viewPoint.x / view.bounds.width)),
                y: max(0, min(1, viewPoint.y / view.bounds.height))
            )
            onDoubleTapToLockAI?(viewPoint, devicePoint, normalizedScreen)
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began,
                  let view = gesture.view as? PreviewUIView,
                  view.bounds.width > 10, view.bounds.height > 10 else { return }
            syncVisibleViewport(for: view)
            let viewPoint = gesture.location(in: view)
            let devicePoint = view.previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)
            onLongPressAEAFLock?(viewPoint, devicePoint)
        }
    }
}

final class PreviewUIView: UIView {
    var onLayoutUpdated: ((PreviewUIView) -> Void)?

    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayoutUpdated?(self)
    }
}
