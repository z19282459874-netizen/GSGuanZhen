import CoreImage
import CoreVideo
import Foundation
import Metal
import MetalKit
import QuartzCore
import SwiftUI

/// 60fps Metal GPU 真 3D LUT 实时取景渲染器（v4.3 零主线程阻塞架构）：
/// 在独立 `.userInteractive` 后台队列直接向 `CAMetalLayer` 提交 33³ `CIColorCubeWithColorSpace` + 色温 + 暗角渲染，
/// 彻底脱离主线程与 AI 推理队列，并内置非阻塞 GPU 忙碌丢帧门控，保证取景器与 UI 交互双 60fps 丝滑。
final class MetalLUTRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let ciContext: CIContext?
    private let renderQueue = DispatchQueue(label: "com.gs.guanzhen.metal.render", qos: .userInteractive)

    private let stateLock = NSLock()
    private var activeLUTID: String?
    private var activeFallbackPreset: MasterTonePreset = .natural
    private var activeOptics: FilmOpticsSettings = .subtle
    private var isToneEnabled: Bool = true
    private var isMirroredFront: Bool = false
    private var cachedDrawableSize: CGSize = .zero
    private var cachedPixelFormat: MTLPixelFormat = .bgra8Unorm
    private var isEncodingFrame: Bool = false

    weak var attachedView: MTKView?
    private weak var metalLayer: CAMetalLayer?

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

        let layer = view.layer as? CAMetalLayer
        layer?.presentsWithTransaction = false
        layer?.framebufferOnly = false
        layer?.maximumDrawableCount = 3

        stateLock.lock()
        self.cachedDrawableSize = view.drawableSize
        self.cachedPixelFormat = view.colorPixelFormat
        stateLock.unlock()

        attachedView = view
        metalLayer = layer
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

    /// 相机视频流回调入口（非阻塞立即返回 < 0.1ms，在独立后台 Metal 队列完成 GPU 渲染，零主线程占用）
    func enqueueFrame(pixelBuffer: CVPixelBuffer, isFrontCamera: Bool) {
        guard isSupported, let layer = metalLayer else { return }

        stateLock.lock()
        if isEncodingFrame {
            stateLock.unlock()
            return
        }
        isEncodingFrame = true
        let mirrored = isMirroredFront
        let lutID = activeLUTID
        let fallback = activeFallbackPreset
        let optics = activeOptics
        let toneOn = isToneEnabled
        let drawableSize = cachedDrawableSize
        let pixelFormat = cachedPixelFormat
        stateLock.unlock()

        renderQueue.async { [weak self, weak layer] in
            guard let self else { return }
            defer {
                self.stateLock.lock()
                self.isEncodingFrame = false
                self.stateLock.unlock()
            }

            guard let layer,
                  let commandQueue = self.commandQueue,
                  let ciContext = self.ciContext,
                  drawableSize.width > 1,
                  drawableSize.height > 1 else {
                return
            }

            autoreleasepool {
                guard let drawable = layer.nextDrawable(),
                      let commandBuffer = commandQueue.makeCommandBuffer() else {
                    return
                }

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

                // 与 AVCaptureVideoPreviewLayer.resizeAspectFill 严格 1:1 像素对齐（居中铺满无形变）
                let srcW = max(1, graded.extent.width)
                let srcH = max(1, graded.extent.height)
                let scale = max(drawableSize.width / srcW, drawableSize.height / srcH)
                let scaledW = srcW * scale
                let scaledH = srcH * scale
                let offsetX = (drawableSize.width - scaledW) * 0.5
                let offsetY = (drawableSize.height - scaledH) * 0.5

                let transformed = graded
                    .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                    .transformed(by: CGAffineTransform(translationX: offsetX, y: offsetY))

                let destination = CIRenderDestination(
                    width: Int(drawableSize.width),
                    height: Int(drawableSize.height),
                    pixelFormat: pixelFormat,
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
    }

    func clear() {
        stateLock.lock()
        isEncodingFrame = false
        stateLock.unlock()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        stateLock.lock()
        cachedDrawableSize = size
        cachedPixelFormat = view.colorPixelFormat
        stateLock.unlock()
    }

    func draw(in view: MTKView) {
        // 渲染已完全迁移至 renderQueue 直写 CAMetalLayer，此处无需主线程绘制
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
