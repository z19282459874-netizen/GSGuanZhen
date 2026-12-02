import AVFoundation
import Foundation
import UIKit

/// 芯片算力档位，用于自动调优 AI 帧率、模型精度与 48MP/ProRAW 解锁
enum DevicePerformanceTier: String {
    case flagship = "Flagship" // A17 Pro / A18 / A18 Pro / A19+
    case high = "High"         // A15 / A16
    case standard = "Standard" // A14 及更早

    /// 光流高频追踪间隔（秒，v4.3 极致 60fps 优先：后台 20–30fps + One-Euro 插值兼顾丝滑与零发热）
    var trackingInterval: CFTimeInterval {
        switch self {
        case .flagship: return 1.0 / 30.0
        case .high: return 1.0 / 24.0
        case .standard: return 1.0 / 20.0
        }
    }

    /// YOLO11m 目标检测中频间隔（秒，错峰调度避免抢占视频流）
    var detectorInterval: CFTimeInterval {
        switch self {
        case .flagship: return 0.30  // ~3.3 fps
        case .high: return 0.36      // ~2.8 fps
        case .standard: return 0.45  // ~2.2 fps
        }
    }

    /// DeepLabV3 场景分割低频间隔（秒，与中频严格错峰）
    var segmenterInterval: CFTimeInterval {
        switch self {
        case .flagship: return 1.10  // ~0.9 fps
        case .high: return 1.30      // ~0.77 fps
        case .standard: return 1.60  // ~0.62 fps
        }
    }
}

/// 智能机型识别器：读取 utsname 硬件标识，精确识别 iPhone 机型、芯片档位、48MP/ProRAW 与 Camera Control 支持
final class DeviceCapabilityManager {
    static let shared = DeviceCapabilityManager()

    let machineIdentifier: String
    let marketingName: String
    let performanceTier: DevicePerformanceTier
    let supportsCameraControlHardware: Bool
    let supports48MP: Bool
    let supportsProRAW: Bool

    private init() {
        var systemInfo = utsname()
        uname(&systemInfo)
        let id = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(validatingUTF8: $0) ?? "iPhone"
            }
        }
        self.machineIdentifier = id

        let profile = Self.resolveProfile(for: id)
        self.marketingName = profile.name
        self.performanceTier = profile.tier
        self.supportsCameraControlHardware = profile.cameraControl
        self.supports48MP = profile.supports48MP
        self.supportsProRAW = profile.supportsProRAW
    }

    /// 是否支持在当前系统与硬件上启用 iPhone 16+ 相机控制按钮
    var isCameraControlAvailable: Bool {
        if #available(iOS 18.0, *) {
            return supportsCameraControlHardware
        }
        return false
    }

    /// 获取用于水印显示的简洁型号名
    var watermarkDeviceName: String {
        marketingName
    }

    private struct DeviceProfile {
        let name: String
        let tier: DevicePerformanceTier
        let cameraControl: Bool
        let supports48MP: Bool
        let supportsProRAW: Bool
    }

    private static func resolveProfile(for id: String) -> DeviceProfile {
        switch id {
        // iPhone 17 系列（前瞻兼容 iPhone18,x）
        case "iPhone18,1": return DeviceProfile(name: "iPhone 17 Pro", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: true)
        case "iPhone18,2": return DeviceProfile(name: "iPhone 17 Pro Max", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: true)
        case "iPhone18,3": return DeviceProfile(name: "iPhone 17", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: false)
        case "iPhone18,4": return DeviceProfile(name: "iPhone 17 Air", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: false)

        // iPhone 16 系列（原生侧边 Camera Control 按钮）
        case "iPhone17,1": return DeviceProfile(name: "iPhone 16 Pro", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: true)
        case "iPhone17,2": return DeviceProfile(name: "iPhone 16 Pro Max", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: true)
        case "iPhone17,3": return DeviceProfile(name: "iPhone 16", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: false)
        case "iPhone17,4": return DeviceProfile(name: "iPhone 16 Plus", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: false)
        case "iPhone17,5": return DeviceProfile(name: "iPhone 16e", tier: .flagship, cameraControl: false, supports48MP: true, supportsProRAW: false)

        // iPhone 15 系列
        case "iPhone16,1": return DeviceProfile(name: "iPhone 15 Pro", tier: .flagship, cameraControl: false, supports48MP: true, supportsProRAW: true)
        case "iPhone16,2": return DeviceProfile(name: "iPhone 15 Pro Max", tier: .flagship, cameraControl: false, supports48MP: true, supportsProRAW: true)
        case "iPhone15,4": return DeviceProfile(name: "iPhone 15", tier: .high, cameraControl: false, supports48MP: true, supportsProRAW: false)
        case "iPhone15,5": return DeviceProfile(name: "iPhone 15 Plus", tier: .high, cameraControl: false, supports48MP: true, supportsProRAW: false)

        // iPhone 14 系列
        case "iPhone15,2": return DeviceProfile(name: "iPhone 14 Pro", tier: .high, cameraControl: false, supports48MP: true, supportsProRAW: true)
        case "iPhone15,3": return DeviceProfile(name: "iPhone 14 Pro Max", tier: .high, cameraControl: false, supports48MP: true, supportsProRAW: true)
        case "iPhone14,7": return DeviceProfile(name: "iPhone 14", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone14,8": return DeviceProfile(name: "iPhone 14 Plus", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)

        // iPhone 13 系列
        case "iPhone14,2": return DeviceProfile(name: "iPhone 13 Pro", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: true)
        case "iPhone14,3": return DeviceProfile(name: "iPhone 13 Pro Max", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: true)
        case "iPhone14,4": return DeviceProfile(name: "iPhone 13 mini", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone14,5": return DeviceProfile(name: "iPhone 13", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)

        // iPhone 12 系列
        case "iPhone13,3": return DeviceProfile(name: "iPhone 12 Pro", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: true)
        case "iPhone13,4": return DeviceProfile(name: "iPhone 12 Pro Max", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: true)
        case "iPhone13,1": return DeviceProfile(name: "iPhone 12 mini", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone13,2": return DeviceProfile(name: "iPhone 12", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: false)

        // iPhone SE & 11
        case "iPhone14,6": return DeviceProfile(name: "iPhone SE (3rd)", tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone12,1": return DeviceProfile(name: "iPhone 11", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone12,3": return DeviceProfile(name: "iPhone 11 Pro", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: false)
        case "iPhone12,5": return DeviceProfile(name: "iPhone 11 Pro Max", tier: .standard, cameraControl: false, supports48MP: false, supportsProRAW: false)

        default:
            // 未来新型号（iPhone19,x+）默认视为旗舰并开启 Camera Control 支持
            if id.hasPrefix("iPhone") {
                let parts = id.dropFirst(6).split(separator: ",")
                if let major = parts.first.flatMap({ Int($0) }), major >= 17 {
                    return DeviceProfile(name: "iPhone Pro", tier: .flagship, cameraControl: true, supports48MP: true, supportsProRAW: true)
                }
            }
            return DeviceProfile(name: UIDevice.current.model, tier: .high, cameraControl: false, supports48MP: false, supportsProRAW: false)
        }
    }
}
