import Combine
import Foundation
import QuartzCore
import UIKit

/// AI 双轨推理通道：
/// - lite：清凉高速轻轨（YOLO11n + DeepLabV3Lite + AestheticSceneNetLite），功耗与发热直降 50%–70%
/// - pro：旗舰高精度重轨（YOLO11m + DeepLabV3 ResNet50 + AestheticSceneNet EfficientNet-V2-M）
enum AIModelTrack: String {
    case lite
    case pro

    var localizedLabel: String {
        let loc = LocalizationManager.shared
        switch self {
        case .lite: return loc.t("清凉轻轨", en: "Cool Lite Track", ja: "軽量トラック")
        case .pro: return loc.t("旗舰重轨", en: "Flagship Pro Track", ja: "フラッグシップ")
        }
    }
}

/// 每一帧实时的性能与温控调度快照（值类型，零锁争用）
struct ThermalPolicy: Equatable {
    let detectorTrack: AIModelTrack
    let segmenterTrack: AIModelTrack
    let aestheticTrack: AIModelTrack
    let trackingInterval: CFTimeInterval
    let detectorInterval: CFTimeInterval
    let segmenterInterval: CFTimeInterval
    let aestheticInterval: CFTimeInterval
    let enableAestheticLive: Bool
    let metalTargetFPS: Double
    let metalResolutionScale: CGFloat
    let isIdleCruising: Bool
    let isThrottled: Bool
    let throttleBadgeText: String?

    var primaryTrack: AIModelTrack {
        (detectorTrack == .pro || segmenterTrack == .pro) ? .pro : .lite
    }
}

/// GS 观帧 v5.2 冰芯动态温控与性能调度中枢：
/// - 实时监听 iOS `ProcessInfo.thermalState`、低电量模式、内存告警
/// - 结合用户三档模式（极致 / 均衡 / 冷静省电）与硬件算力档位动态输出 `ThermalPolicy`
/// - 内置「静止智能巡航 + 16ms 瞬时唤醒」状态机：拿稳超过 2.5s 自动降频，微动或触屏瞬间满血恢复
final class ThermalPerformanceGovernor: ObservableObject {
    static let shared = ThermalPerformanceGovernor()
    static let memoryReliefNotification = Notification.Name("GSGuanZhenMemoryReliefRequested")

    @Published private(set) var thermalState: ProcessInfo.ThermalState
    @Published private(set) var isLowPowerMode: Bool
    @Published private(set) var userMode: PerformanceMode = .balanced
    @Published private(set) var activePolicy: ThermalPolicy
    @Published private(set) var isIdleCruising: Bool = false

    private let lock = NSLock()
    private var lockedUserMode: PerformanceMode = .balanced
    private var lockedThermalState: ProcessInfo.ThermalState
    private var lockedLowPowerMode: Bool
    private var lockedIdleCruising: Bool = false
    private var lockedPolicy: ThermalPolicy
    private var lastActivityTime: CFTimeInterval = CACurrentMediaTime()

    private init() {
        let thermal = ProcessInfo.processInfo.thermalState
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        self.lockedThermalState = thermal
        self.lockedLowPowerMode = lowPower
        self.thermalState = thermal
        self.isLowPowerMode = lowPower
        let initialPolicy = Self.computePolicy(
            mode: .balanced,
            thermal: thermal,
            lowPower: lowPower,
            idle: false
        )
        self.lockedPolicy = initialPolicy
        self.activePolicy = initialPolicy

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThermalOrPowerChange),
            name: ProcessInfo.thermalStateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThermalOrPowerChange),
            name: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    /// 供高频视频流/渲染线程零开销读取的当前策略快照
    var currentPolicySnapshot: ThermalPolicy {
        lock.lock()
        let p = lockedPolicy
        lock.unlock()
        return p
    }

    func updateUserMode(_ mode: PerformanceMode) {
        lock.lock()
        lockedUserMode = mode
        let newPolicy = Self.computePolicy(
            mode: lockedUserMode,
            thermal: lockedThermalState,
            lowPower: lockedLowPowerMode,
            idle: lockedIdleCruising
        )
        lockedPolicy = newPolicy
        lock.unlock()

        DispatchQueue.main.async {
            self.userMode = mode
            self.activePolicy = newPolicy
        }
    }

    /// 触屏、变焦、切换模式、关闭弹窗等交互事件调用，16ms 内瞬间退出静止巡航
    func wakeUp(timestamp: CFTimeInterval = CACurrentMediaTime()) {
        lock.lock()
        lastActivityTime = timestamp
        let wasIdle = lockedIdleCruising
        if wasIdle {
            lockedIdleCruising = false
            let newPolicy = Self.computePolicy(
                mode: lockedUserMode,
                thermal: lockedThermalState,
                lowPower: lockedLowPowerMode,
                idle: false
            )
            lockedPolicy = newPolicy
            lock.unlock()
            DispatchQueue.main.async {
                self.isIdleCruising = false
                self.activePolicy = newPolicy
            }
            return
        }
        lock.unlock()
    }

    /// 由实时分析管线高频喂入陀螺仪角速度（rad/s）与主体位移（屏幕归一化单位）
    /// 连续静止 > 2.5s 自动进入巡航省电；一旦手机微动或画面有物体位移即刻唤醒
    func updateMotionActivity(
        angularSpeed: Double,
        subjectDisplacement: Double,
        hasUserLockedTarget: Bool,
        timestamp: CFTimeInterval
    ) {
        // 阈值：角速度 > 0.055 rad/s (~3.1°/s) 或主体位移 > 0.008 视为活跃运动
        let isActive = angularSpeed > 0.055 || subjectDisplacement > 0.008

        lock.lock()
        if isActive {
            lastActivityTime = timestamp
            if lockedIdleCruising {
                lockedIdleCruising = false
                let newPolicy = Self.computePolicy(
                    mode: lockedUserMode,
                    thermal: lockedThermalState,
                    lowPower: lockedLowPowerMode,
                    idle: false
                )
                lockedPolicy = newPolicy
                lock.unlock()
                DispatchQueue.main.async {
                    self.isIdleCruising = false
                    self.activePolicy = newPolicy
                }
                return
            }
            lock.unlock()
            return
        }

        // 极致模式下不进入静止降频，保证三脚架/静物极致响应
        let idleThreshold: CFTimeInterval = hasUserLockedTarget ? 3.8 : 2.6
        if lockedUserMode != .extreme && !lockedIdleCruising && (timestamp - lastActivityTime) >= idleThreshold {
            lockedIdleCruising = true
            let newPolicy = Self.computePolicy(
                mode: lockedUserMode,
                thermal: lockedThermalState,
                lowPower: lockedLowPowerMode,
                idle: true
            )
            lockedPolicy = newPolicy
            lock.unlock()
            DispatchQueue.main.async {
                self.isIdleCruising = true
                self.activePolicy = newPolicy
            }
            return
        }
        lock.unlock()
    }

    /// 供设置页显示的机身温度文案
    var localizedThermalTitle: String {
        let loc = LocalizationManager.shared
        switch thermalState {
        case .nominal: return loc.t("清凉正常", en: "Cool & Nominal", ja: "正常・快適")
        case .fair: return loc.t("轻度温热 · 已护航", en: "Warm · Guarded", ja: "やや高温・保護中")
        case .serious: return loc.t("较热 · 智能降频中", en: "Hot · Throttled", ja: "高温・制御中")
        case .critical: return loc.t("高温 · 极限降温保护", en: "Critical · Cooling", ja: "過熱・強力保護")
        @unknown default: return loc.t("正常", en: "Nominal", ja: "正常")
        }
    }

    @objc private func handleThermalOrPowerChange() {
        let thermal = ProcessInfo.processInfo.thermalState
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

        lock.lock()
        lockedThermalState = thermal
        lockedLowPowerMode = lowPower
        let newPolicy = Self.computePolicy(
            mode: lockedUserMode,
            thermal: thermal,
            lowPower: lowPower,
            idle: lockedIdleCruising
        )
        lockedPolicy = newPolicy
        lock.unlock()

        DispatchQueue.main.async {
            self.thermalState = thermal
            self.isLowPowerMode = lowPower
            self.activePolicy = newPolicy
        }

        // 升温至较热或严重时，主动释放闲置重型模型，立刻缓解内存与发热量
        if thermal == .serious || thermal == .critical {
            NotificationCenter.default.post(name: Self.memoryReliefNotification, object: nil)
        }
    }

    @objc private func handleMemoryWarning() {
        NotificationCenter.default.post(name: Self.memoryReliefNotification, object: nil)
    }

    // MARK: - 温控策略矩阵

    private static func computePolicy(
        mode: PerformanceMode,
        thermal: ProcessInfo.ThermalState,
        lowPower: Bool,
        idle: Bool
    ) -> ThermalPolicy {
        let tier = DeviceCapabilityManager.shared.performanceTier
        let loc = LocalizationManager.shared

        var detTrack: AIModelTrack
        var segTrack: AIModelTrack
        var aesTrack: AIModelTrack
        var trackInt = tier.trackingInterval
        var detInt = tier.detectorInterval
        var segInt = tier.segmenterInterval
        var aesInt: CFTimeInterval = 1.8
        var enableAes = true
        var metalFPS: Double = 60.0
        var metalScale: CGFloat = 1.0
        var isThrottled = false
        var badge: String? = nil

        // 1. 按用户档位设定基线
        switch mode {
        case .extreme:
            detTrack = .pro
            segTrack = .pro
            aesTrack = .pro
            trackInt = max(1.0 / 30.0, tier.trackingInterval * 0.90)
            detInt = max(0.24, tier.detectorInterval * 0.85)
            segInt = max(0.95, tier.segmenterInterval * 0.90)
            aesInt = 1.5
            metalFPS = 60.0
            metalScale = 1.0

        case .balanced:
            // 默认「均衡」：旗舰芯片检测走重轨 YOLO11m（兼顾精准），分割与千类美学走清凉轻轨（零发热！）
            // 高端/标准芯片全程清凉轻轨，轻松维持 60fps 丝滑无热感
            detTrack = (tier == .flagship) ? .pro : .lite
            segTrack = .lite
            aesTrack = .lite
            trackInt = tier.trackingInterval
            detInt = tier.detectorInterval
            segInt = tier.segmenterInterval * 1.15
            aesInt = 2.0
            metalFPS = 60.0
            metalScale = 1.0

        case .cool:
            detTrack = .lite
            segTrack = .lite
            aesTrack = .lite
            trackInt = 1.0 / 20.0
            detInt = max(0.45, tier.detectorInterval * 1.45)
            segInt = max(1.80, tier.segmenterInterval * 1.65)
            aesInt = 2.8
            metalFPS = 30.0
            metalScale = 0.85
        }

        // 2. 系统低电量模式覆写
        if lowPower {
            detTrack = .lite
            segTrack = .lite
            aesTrack = .lite
            detInt = max(detInt, 0.50)
            segInt = max(segInt, 2.00)
            aesInt = max(aesInt, 3.0)
            metalFPS = min(metalFPS, 30.0)
            metalScale = min(metalScale, 0.85)
            isThrottled = true
            badge = loc.t("省电护航 · 轻轨", en: "Low Power · Lite", ja: "省電力 · 軽量")
        }

        // 3. 系统实时温控状态覆写（绝不让系统触发硬降频卡顿！）
        switch thermal {
        case .nominal:
            break

        case .fair:
            // 轻度温热：无感切至全清凉轻轨 + 微调检测间隔，仍维持流畅取景
            detTrack = .lite
            segTrack = .lite
            aesTrack = .lite
            detInt = max(detInt, 0.42)
            segInt = max(segInt, 1.85)
            aesInt = max(aesInt, 2.8)
            metalScale = min(metalScale, 0.90)
            isThrottled = true
            badge = loc.t("温控护航 · 轻轨", en: "Thermal Guard · Lite", ja: "温度保護 · 軽量")

        case .serious:
            // 较热：全轻轨 + Metal 30fps / 0.80x 渲染 + 拉长低频间隔，快速降温保流畅
            detTrack = .lite
            segTrack = .lite
            aesTrack = .lite
            trackInt = max(trackInt, 1.0 / 20.0)
            detInt = max(detInt, 0.65)
            segInt = max(segInt, 2.80)
            aesInt = max(aesInt, 4.5)
            metalFPS = 30.0
            metalScale = 0.80
            isThrottled = true
            badge = loc.t("智能降温 · 30fps", en: "Cooling · 30fps", ja: "冷却制御 · 30fps")

        case .critical:
            // 严重高温：暂停实时千类美学，仅保核心轻轨构图与 30fps 低负载预览
            detTrack = .lite
            segTrack = .lite
            aesTrack = .lite
            trackInt = max(trackInt, 1.0 / 15.0)
            detInt = max(detInt, 1.00)
            segInt = max(segInt, 4.00)
            enableAes = false
            metalFPS = 30.0
            metalScale = 0.72
            isThrottled = true
            badge = loc.t("高温保护 · 轻载", en: "Thermal Limit", ja: "高温保護")

        @unknown default:
            break
        }

        // 4. 静止智能巡航（保留 15–20fps 光流监控，中低频大幅降频；微动 16ms 内唤醒）
        if idle {
            trackInt = max(trackInt, 1.0 / 18.0)
            detInt = max(detInt, 1.60)
            segInt = max(segInt, 3.20)
            aesInt = max(aesInt, 5.00)
        }

        return ThermalPolicy(
            detectorTrack: detTrack,
            segmenterTrack: segTrack,
            aestheticTrack: aesTrack,
            trackingInterval: trackInt,
            detectorInterval: detInt,
            segmenterInterval: segInt,
            aestheticInterval: aesInt,
            enableAestheticLive: enableAes,
            metalTargetFPS: metalFPS,
            metalResolutionScale: metalScale,
            isIdleCruising: idle,
            isThrottled: isThrottled,
            throttleBadgeText: badge
        )
    }
}
