import SwiftUI
import UIKit

/// GS Frame v9.0 真·系统级横屏方向控制器（无视 iOS 控制中心「竖排方向锁定」）
/// - 通过 `GSAppDelegate.supportedInterfaceOrientationsFor` + iOS 16+ `UIWindowScene.requestGeometryUpdate`
///   将 60Hz CoreMotion 物理握持方向直接映射为原生系统横竖屏（状态栏、安全区、弹窗、暗房、遮幅全链路原生横屏）
/// - 支持一键「方向锁定」与「65:24 / 2.39:1 一键强制横屏」
final class GSAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationController.shared.currentSupportedMask
    }
}

final class OrientationController: ObservableObject {
    static let shared = OrientationController()

    @Published private(set) var activeInterfaceOrientation: UIInterfaceOrientation = .portrait
    @Published var isOrientationLocked: Bool = false

    /// 供 `UIApplicationDelegate` 同步读取（始终在主线程更新）
    private(set) var currentSupportedMask: UIInterfaceOrientationMask = .portrait

    /// 用户手动点击「一键横屏」时的宽限期，避免刚点横屏就被当前竖握重力立刻拉回
    private var manualOverrideActive: Bool = false
    private var lastAppliedMask: UIInterfaceOrientationMask = .portrait
    private var lastSwitchTime: CFTimeInterval = 0

    private init() {}

    var isLandscape: Bool {
        activeInterfaceOrientation == .landscapeLeft || activeInterfaceOrientation == .landscapeRight
    }

    /// 响应 60Hz CoreMotion 物理方向变化（自动无视控制中心竖排锁定）
    func applyPhysicalOrientation(_ physical: CaptureOrientation) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard !self.isOrientationLocked else { return }

            let target: (UIInterfaceOrientation, UIInterfaceOrientationMask)
            switch physical {
            case .landscapeLeft:
                // 物理逆时针 90°（灵动岛在左，充电口在右）→ UIInterfaceOrientation.landscapeRight
                target = (.landscapeRight, .landscapeRight)
            case .landscapeRight:
                // 物理顺时针 90°（灵动岛在右，充电口在左）→ UIInterfaceOrientation.landscapeLeft
                target = (.landscapeLeft, .landscapeLeft)
            case .portrait, .portraitUpsideDown:
                target = (.portrait, .portrait)
            }

            // 若用户刚点了「一键横屏」，等到用户真正横握一次后再自动解除手动覆盖，避免一秒后被竖握重力弹回
            if self.manualOverrideActive {
                if target.0 == .landscapeLeft || target.0 == .landscapeRight {
                    self.manualOverrideActive = false
                } else {
                    return
                }
            }

            let now = CACurrentMediaTime()
            if target.1 == self.lastAppliedMask {
                return
            }
            // 防抖保护：0.30s 内不重复触发系统几何重载
            if now - self.lastSwitchTime < 0.30 {
                return
            }

            self.commitOrientation(interfaceOrientation: target.0, mask: target.1)
        }
    }

    /// 一键切换方向锁定（锁定当前竖屏或当前横屏）
    func toggleOrientationLock() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isOrientationLocked.toggle()
            if !self.isOrientationLocked {
                self.manualOverrideActive = false
            }
        }
    }

    /// 竖屏下点「65:24 / 2.39:1 一键横屏」或手动翻转按钮：立即切至最趁手的右手快门真横屏（灵动岛在左）
    func forceToggleLandscape() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.isLandscape {
                self.manualOverrideActive = false
                self.commitOrientation(interfaceOrientation: .portrait, mask: .portrait)
            } else {
                self.manualOverrideActive = true
                self.commitOrientation(interfaceOrientation: .landscapeRight, mask: .landscapeRight)
            }
        }
    }

    /// 显式强制进入真横屏（用于宽银幕快捷胶囊）
    func forceEnterLandscape() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.manualOverrideActive = true
            self.commitOrientation(interfaceOrientation: .landscapeRight, mask: .landscapeRight)
        }
    }

    private func commitOrientation(
        interfaceOrientation: UIInterfaceOrientation,
        mask: UIInterfaceOrientationMask
    ) {
        lastAppliedMask = mask
        lastSwitchTime = CACurrentMediaTime()
        currentSupportedMask = mask
        activeInterfaceOrientation = interfaceOrientation

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                window.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if #available(iOS 16.0, *) {
                let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
                windowScene.requestGeometryUpdate(prefs) { _ in }
            }
        }
    }
}
