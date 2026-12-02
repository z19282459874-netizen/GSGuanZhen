import CoreImage
import CoreVideo
import Foundation
import Metal
import MetalKit
import SwiftUI

/// 60fps Metal GPU 真 3D LUT 实时取景渲染器：
/// 直接将相机 `CVPixelBuffer` 在 GPU 端经过 33³ `CIColorCubeWithColorSpace` + 色温 + 暗角渲染到 `MTKView`，
/// 零 CPU 回读，确保「取景器所见 = 成片所得」。
final class MetalLUTRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let ciContext: CIContext?
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    private let stateLock = NSLock()
    private var latestImage: CIImage?
    private var activeLUTID: String?
    private var activeFallbackPreset: MasterTonePreset = .natural
    private var activeOptics: FilmOpticsSettings = .subtle
    private var isToneEnabled: Bool = true
    private var isMirroredFront: Bool = false

    weak var attachedView: MTKView?

    override init() {
        let dev = MTLCreateSystemDefaultDevice()
        self.device = dev
        self.commandQueue = dev?.makeCommandQueue()
        if let dev {
            self.ciContext = CIContext(
                mtlDevice: dev,
                options: [
                    .cacheIntermediates: false,
                    .workingColorSpace: CGColorSpaceCreateDeviceRGB()
                ]
            )
        } else {
            self.ciContext = nil
        }
        super.init()
    }

    var isSupported: Bool {
        device != nil && commandQueue != nil && ciContext != nil
    }

    func attach(to view: MTKView) {
        guard let device else { return }
        view.device = device
        view.framebufferOnly = false
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0.027, 0.063, 0.094, 1.0)
        view.delegate = self
        attachedView = view
    }

    func updateLook(
        lutID: String?,
        fallbackPreset: MasterTonePreset,
        optics: FilmOpticsSettings,
        isEnabled: Bool,
        isMirroredFront: Bool
    ) {
        stateLock.lock()
        self.activeLUTID = lutID
        self.activeFallbackPreset = fallbackPreset
        self.activeOptics = optics
        self.isToneEnabled = isEnabled
        self.isMirroredFront = isMirroredFront
        stateLock.unlock()
    }

    /// 相机视频流回调入口（在后台 visionQueue 调用，触发 GPU 按帧渲染）
    func enqueueFrame(pixelBuffer: CVPixelBuffer, isFrontCamera: Bool) {
        guard let view = attachedView, isSupported else { return }

        stateLock.lock()
        let mirrored = isMirroredFront
        let lutID = activeLUTID
        let fallback = activeFallbackPreset
        let optics = activeOptics
        let toneOn = isToneEnabled
        stateLock.unlock()

        let orientation: CGImagePropertyOrientation
        if isFrontCamera {
            orientation = mirrored ? .leftMirrored : .left
        } else {
            orientation = .right
        }

        var ciImage = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let origin = ciImage.extent.origin
        if origin.x != 0 || origin.y != 0 {
            ciImage = ciImage.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
        }

        let graded = MasterToneProcessor.applyRealtimeLUT(
            to: ciImage,
            lutID: lutID,
            fallbackPreset: fallback,
            optics: optics,
            isEnabled: toneOn
        )

        stateLock.lock()
        self.latestImage = graded
        stateLock.unlock()

        DispatchQueue.main.async { [weak view] in
            view?.draw()
        }
    }

    func clear() {
        stateLock.lock()
        latestImage = nil
        stateLock.unlock()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let commandQueue,
              let ciContext,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return
        }

        stateLock.lock()
        let image = latestImage
        stateLock.unlock()

        guard let image else {
            commandBuffer.present(drawable)
            commandBuffer.commit()
            return
        }

        let drawableSize = view.drawableSize
        guard drawableSize.width > 1, drawableSize.height > 1 else { return }

        // 与 AVCaptureVideoPreviewLayer.resizeAspectFill 严格 1:1 像素对齐（居中铺满无形变）
        let srcW = max(1, image.extent.width)
        let srcH = max(1, image.extent.height)
        let scale = max(drawableSize.width / srcW, drawableSize.height / srcH)
        let scaledW = srcW * scale
        let scaledH = srcH * scale
        let offsetX = (drawableSize.width - scaledW) * 0.5
        let offsetY = (drawableSize.height - scaledH) * 0.5

        let transformed = image
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: offsetX, y: offsetY))

        let destination = CIRenderDestination(
            width: Int(drawableSize.width),
            height: Int(drawableSize.height),
            pixelFormat: view.colorPixelFormat,
            commandBuffer: commandBuffer,
            mtlTextureProvider: { drawable.texture }
        )

        do {
            try ciContext.startTask(toRender: transformed, to: destination)
        } catch {}

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

/// SwiftUI 透明触控穿透的 Metal 真 3D LUT 实时取景层（覆盖在底层预览层之上，手势与硬件按钮完全穿透给底层）
struct MetalLUTPreviewView: UIViewRepresentable {
    let renderer: MetalLUTRenderer

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isOpaque = true
        renderer.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        if renderer.attachedView !== uiView {
            renderer.attach(to: uiView)
        }
    }
}
