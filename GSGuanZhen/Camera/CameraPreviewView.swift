import AVFoundation
import AVKit
import SwiftUI
import UIKit

/// SwiftUI 封装的 AVFoundation 实时相机预览层：
/// 1. 暴露精确的 layerRectConverted(fromMetadataOutputRect:) 解决 aspectFill 坐标偏移
/// 2. 支持轻点对焦 + 轻点锁定任意物体（精准反算为传感器归一化坐标）
/// 3. 原生接入 iOS 17.2+ AVCaptureEventInteraction（iPhone 16 侧边按钮重按快门 + 旧机型音量键快门）
struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let cameraPosition: AVCaptureDevice.Position
    let overlayStore: TrackingOverlayStore
    var onTapToFocusAndLock: ((CGPoint, CGPoint, CGPoint) -> Void)? // (viewPoint, devicePoint, portraitNormalizedPoint)
    var onHardwareShutter: (() -> Void)?

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        view.addGestureRecognizer(tap)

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

        bindCoordinateConverters(view: view)
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        context.coordinator.cameraPosition = cameraPosition
        context.coordinator.onTapToFocusAndLock = onTapToFocusAndLock
        context.coordinator.onHardwareShutter = onHardwareShutter
        bindCoordinateConverters(view: uiView)
    }

    private func bindCoordinateConverters(view: PreviewUIView) {
        let pos = cameraPosition
        overlayStore.normalizedRectToLayerRect = { [weak view] rect in
            guard let view, view.bounds.width > 10, view.bounds.height > 10 else {
                return .zero
            }
            let metaRect: CGRect
            if pos == .front {
                metaRect = CGRect(
                    x: rect.minY,
                    y: rect.minX,
                    width: rect.height,
                    height: rect.width
                )
            } else {
                metaRect = CGRect(
                    x: rect.minY,
                    y: max(0, 1.0 - rect.maxX),
                    width: rect.height,
                    height: rect.width
                )
            }
            return view.previewLayer.layerRectConverted(fromMetadataOutputRect: metaRect)
        }

        overlayStore.normalizedPointToLayerPoint = { [weak view] pt in
            guard let view, view.bounds.width > 10, view.bounds.height > 10 else {
                return .zero
            }
            let metaPt: CGPoint
            if pos == .front {
                metaPt = CGPoint(x: pt.y, y: pt.x)
            } else {
                metaPt = CGPoint(x: pt.y, y: 1.0 - pt.x)
            }
            return view.previewLayer.layerPointConverted(fromCaptureDevicePoint: metaPt)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            cameraPosition: cameraPosition,
            onTapToFocusAndLock: onTapToFocusAndLock,
            onHardwareShutter: onHardwareShutter
        )
    }

    final class Coordinator: NSObject {
        var cameraPosition: AVCaptureDevice.Position
        var onTapToFocusAndLock: ((CGPoint, CGPoint, CGPoint) -> Void)?
        var onHardwareShutter: (() -> Void)?

        init(
            cameraPosition: AVCaptureDevice.Position,
            onTapToFocusAndLock: ((CGPoint, CGPoint, CGPoint) -> Void)?,
            onHardwareShutter: (() -> Void)?
        ) {
            self.cameraPosition = cameraPosition
            self.onTapToFocusAndLock = onTapToFocusAndLock
            self.onHardwareShutter = onHardwareShutter
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? PreviewUIView else { return }
            let viewPoint = gesture.location(in: view)
            let devicePoint = view.previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)

            let normalizedPortrait: CGPoint
            if cameraPosition == .front {
                normalizedPortrait = CGPoint(
                    x: max(0, min(1, devicePoint.y)),
                    y: max(0, min(1, devicePoint.x))
                )
            } else {
                normalizedPortrait = CGPoint(
                    x: max(0, min(1, 1.0 - devicePoint.y)),
                    y: max(0, min(1, devicePoint.x))
                )
            }

            onTapToFocusAndLock?(viewPoint, devicePoint, normalizedPortrait)
        }
    }
}

final class PreviewUIView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }
}
