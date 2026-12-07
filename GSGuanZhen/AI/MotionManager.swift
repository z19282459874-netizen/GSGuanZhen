import CoreGraphics
import CoreMotion
import Foundation
import QuartzCore

/// 60Hz 机身姿态、物理横竖屏方向与陀螺仪角速度快照（用于全方向 0.1° 水平仪、俯拍检测、防手抖监测与 3D 运镜追踪补偿）
struct MotionSnapshot: Equatable {
    let horizon: HorizonStatus
    /// 竖屏锁定坐标系下的角速度（rad/s，右手定则）：
    /// - pitchRate (rot.x) > 0 表示手机顶部朝用户低头
    /// - yawRate (rot.y) > 0 表示镜头向左转
    let pitchRate: Double
    let yawRate: Double
    /// 综合手抖角速度（rad/s），用于安全快门防糊片预警
    let handShakeRate: Double
    let orientation: CaptureOrientation
    let timestamp: CFTimeInterval

    static let neutral = MotionSnapshot(
        horizon: .neutral,
        pitchRate: 0,
        yawRate: 0,
        handShakeRate: 0,
        orientation: .portrait,
        timestamp: 0
    )
}

/// 实时监听机身重力方向与陀螺仪角速度（60Hz），驱动零重载横屏拍摄与 60fps 光流/卡尔曼惯性补偿
final class MotionManager {
    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private let lock = NSLock()

    private var _latestSnapshot: MotionSnapshot = .neutral
    private var currentOrientation: CaptureOrientation = .portrait
    private var candidateOrientation: CaptureOrientation = .portrait
    private var candidateSinceTime: CFTimeInterval = 0
    private var smoothedShakeRate: Double = 0

    /// 当机身物理方向发生切换时（带滞回防抖），在主线程触发回调驱动 UI/HUD 丝滑旋转
    var onOrientationChanged: ((CaptureOrientation) -> Void)?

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

    var latestOrientation: CaptureOrientation {
        lock.lock()
        defer { lock.unlock() }
        return _latestSnapshot.orientation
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

            // 1. 俯拍检测
            let isTopDown = gravity.z < -0.82

            // 2. 带滞回与 0.16s 稳态防抖的物理横竖屏方向判定
            //    v9.0 放宽低头拍桌面/美食俯仰角容限至 abs(gravity.z) < 0.89（约 63° 倾角仍可顺畅切横屏！）
            let nowTime = CACurrentMediaTime()
            let previousOrientation = self.currentOrientation
            var rawTargetOrientation = previousOrientation
            if abs(gravity.z) < 0.89 {
                let planarMag = max(0.25, hypot(gravity.x, gravity.y))
                let nx = gravity.x / planarMag
                let ny = gravity.y / planarMag
                let enterThreshold = 0.62
                let stayThreshold = 0.54

                switch previousOrientation {
                case .portrait, .portraitUpsideDown:
                    if nx < -enterThreshold && abs(ny) < stayThreshold {
                        rawTargetOrientation = .landscapeLeft
                    } else if nx > enterThreshold && abs(ny) < stayThreshold {
                        rawTargetOrientation = .landscapeRight
                    } else if ny < -enterThreshold {
                        rawTargetOrientation = .portrait
                    }
                case .landscapeLeft, .landscapeRight:
                    if ny < -enterThreshold && abs(nx) < stayThreshold {
                        rawTargetOrientation = .portrait
                    } else if nx < -enterThreshold && abs(ny) < stayThreshold {
                        rawTargetOrientation = .landscapeLeft
                    } else if nx > enterThreshold && abs(ny) < stayThreshold {
                        rawTargetOrientation = .landscapeRight
                    }
                }
            }

            var resolvedOrientation = previousOrientation
            if rawTargetOrientation != previousOrientation {
                if rawTargetOrientation == self.candidateOrientation {
                    if nowTime - self.candidateSinceTime >= 0.16 {
                        resolvedOrientation = rawTargetOrientation
                    }
                } else {
                    self.candidateOrientation = rawTargetOrientation
                    self.candidateSinceTime = nowTime
                }
            } else {
                self.candidateOrientation = previousOrientation
                self.candidateSinceTime = nowTime
            }
            self.currentOrientation = resolvedOrientation

            // 3. 依据当前物理方向解算 0.1° 级水平仪倾角（横屏、竖屏均以 0° 为完全水平）
            let rollRadians: Double
            switch resolvedOrientation {
            case .portrait:
                rollRadians = atan2(gravity.x, -gravity.y)
            case .landscapeLeft:
                // 机身逆时针转 90°（gravity.x ≈ -1）
                rollRadians = atan2(-gravity.y, -gravity.x)
            case .landscapeRight:
                // 机身顺时针转 90°（gravity.x ≈ +1）
                rollRadians = atan2(gravity.y, gravity.x)
            case .portraitUpsideDown:
                rollRadians = atan2(-gravity.x, gravity.y)
            }

            var rollDegrees = rollRadians * 180.0 / .pi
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
                isLevel = abs(rollDegrees) <= 1.8
            }

            let status = HorizonStatus(
                rollDegrees: rollDegrees,
                isLevel: isLevel,
                isTopDown: isTopDown,
                topDownOffset: topDownOffset,
                orientation: resolvedOrientation
            )

            // 平滑手抖角速度（供 AI 副驾防糊片检测）
            let rawShake = sqrt(rot.x * rot.x + rot.y * rot.y + rot.z * rot.z)
            self.smoothedShakeRate = self.smoothedShakeRate * 0.80 + rawShake * 0.20

            let snapshot = MotionSnapshot(
                horizon: status,
                pitchRate: rot.x,
                yawRate: rot.y,
                handShakeRate: self.smoothedShakeRate,
                orientation: resolvedOrientation,
                timestamp: CACurrentMediaTime()
            )

            self.lock.lock()
            self._latestSnapshot = snapshot
            self.lock.unlock()

            if resolvedOrientation != previousOrientation {
                DispatchQueue.main.async { [weak self] in
                    self?.onOrientationChanged?(resolvedOrientation)
                }
            }
        }
    }

    func stop() {
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
    }
}
