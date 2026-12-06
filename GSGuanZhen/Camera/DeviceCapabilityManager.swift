import AVFoundation
import Foundation
import UIKit

/// 芯片算力档位，用于自动调优 AI 帧率、模型精度与 48MP/ProRAW 解锁
enum DevicePerformanceTier: String {
    case flagship = "Flagship" // A17 Pro / A18 / A18 Pro / A19+
    case high = "High"         // A15 / A16
    case standard = "Standard" // A14 及更早

    /// 高频步进间隔（冰芯 2.0：15–20fps 后台追踪 + 60Hz GPU Canvas 临界阻尼插值，兼顾丝滑与极致清凉）
    var trackingInterval: CFTimeInterval {
        switch self {
        case .flagship: return 1.0 / 20.0
        case .high: return 1.0 / 18.0
        case .standard: return 1.0 / 15.0
        }
    }

    /// YOLO 目标检测中频间隔（冰芯 2.0：错峰轻载，彻底告别持续满载发热）
    var detectorInterval: CFTimeInterval {
        switch self {
        case .flagship: return 0.55  // ~1.8 fps
        case .high: return 0.65      // ~1.5 fps
        case .standard: return 0.80  // ~1.25 fps
        }
    }

    /// 场景分类/低频语义间隔（与中频严格错峰，户外才按需启用分割）
    var segmenterInterval: CFTimeInterval {
        switch self {
        case .flagship: return 2.40
        case .high: return 2.80
        case .standard: return 3.40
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
