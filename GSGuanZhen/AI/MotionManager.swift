import CoreGraphics
import CoreMotion
import Foundation
import QuartzCore

/// 60Hz 机身姿态与陀螺仪角速度快照（用于水平仪校正、俯拍检测与运镜视觉位移预测补偿）
struct MotionSnapshot: Equatable {
    let horizon: HorizonStatus
    /// 竖屏握持时的角速度（rad/s，右手定则）：
    /// - pitchRate (rot.x) > 0 表示手机顶部朝用户低头（镜头下压，画面静止物体向上移 dy < 0）
    /// - yawRate (rot.y) > 0 表示镜头向左转（画面静止物体向右移 dx > 0）
    let pitchRate: Double
    let yawRate: Double
    let timestamp: CFTimeInterval

    static let neutral = MotionSnapshot(
        horizon: .neutral,
        pitchRate: 0,
        yawRate: 0,
        timestamp: 0
    )
}

/// 实时监听机身重力方向与陀螺仪角速度（60Hz），为水平仪和 60fps 光流/卡尔曼追踪提供惯性补偿
final class MotionManager {
    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private let lock = NSLock()

    private var _latestSnapshot: MotionSnapshot = .neutral

    var latestStatus: HorizonStatus {
        lock.lock()
        defer { lock.unlock() }
        return _latestSnapshot.horizon
    }

    var latestSnapshot: MotionSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return _latestSnapshot
    }

    init() {
        queue.name = "com.gs.guanzhen.motion"
        queue.maxConcurrentOperationCount = 1
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable, !motionManager.isDeviceMotionActive else {
            return
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let gravity = motion.gravity
            let rot = motion.rotationRate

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

            // 竖屏坐标系：x 轴横贯屏幕左右（绕 x 旋转为俯仰 pitch），y 轴沿屏幕上下（绕 y 旋转为偏航 yaw）
            let snapshot = MotionSnapshot(
                horizon: status,
                pitchRate: rot.x,
                yawRate: rot.y,
                timestamp: CACurrentMediaTime()
            )

            self.lock.lock()
            self._latestSnapshot = snapshot
            self.lock.unlock()
        }
    }

    func stop() {
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
    }
}
