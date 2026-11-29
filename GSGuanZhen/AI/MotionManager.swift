import CoreGraphics
import CoreMotion
import Foundation

/// 实时监听机身重力方向，用于水平仪校正与俯拍场景检测
final class MotionManager {
    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private let lock = NSLock()

    private var _latestStatus: HorizonStatus = .neutral

    var latestStatus: HorizonStatus {
        lock.lock()
        defer { lock.unlock() }
        return _latestStatus
    }

    init() {
        queue.name = "com.gs.guanzhen.motion"
        queue.maxConcurrentOperationCount = 1
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable, !motionManager.isDeviceMotionActive else {
            return
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }

            // 竖屏握持时：gravity.y ≈ -1, gravity.x ≈ 0
            // 当机身向右倾斜时 gravity.x > 0，向左倾斜时 gravity.x < 0
            let isTopDown = gravity.z < -0.82
            let rollRadians = atan2(gravity.x, -gravity.y)
            var rollDegrees = rollRadians * 180.0 / .pi

            // 防止手机倒置时角度跳变，限制在常规手持范围
            if rollDegrees > 90 { rollDegrees -= 180 }
            if rollDegrees < -90 { rollDegrees += 180 }

            let topDownOffset = CGPoint(
                x: max(-1.0, min(1.0, gravity.x * 2.5)),
                y: max(-1.0, min(1.0, -gravity.y * 2.5))
            )

            let isLevel: Bool
            if isTopDown {
                let radialError = hypot(gravity.x, gravity.y)
                isLevel = radialError < 0.045
            } else {
                isLevel = abs(rollDegrees) <= 2.2
            }

            let status = HorizonStatus(
                rollDegrees: rollDegrees,
                isLevel: isLevel,
                isTopDown: isTopDown,
                topDownOffset: topDownOffset
            )

            self.lock.lock()
            self._latestStatus = status
            self.lock.unlock()
        }
    }

    func stop() {
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
    }
}
