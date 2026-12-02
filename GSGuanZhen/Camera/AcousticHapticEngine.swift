import AVFoundation
import CoreHaptics
import Foundation
import UIKit

/// 4 款高保真程序化机械快门声学预设
enum ShutterSoundProfile: String, CaseIterable, Identifiable, Codable {
    case leicaM = "leica_m"
    case hasselblad = "hasselblad"
    case contax = "contax"
    case silent = "silent"

    var id: String { rawValue }

    var localizedName: String {
        let loc = LocalizationManager.shared
        switch self {
        case .leicaM: return loc.t("徕卡 M 布帘", en: "Leica M Cloth", ja: "ライカ M 幕")
        case .hasselblad: return loc.t("哈苏镜间", en: "Hasselblad Leaf", ja: "ハッセル レンズ")
        case .contax: return loc.t("康泰时清脆", en: "Contax Crisp", ja: "コンタックス")
        case .silent: return loc.t("纯净静音", en: "Silent", ja: "サイレント")
        }
    }

    var symbolName: String {
        switch self {
        case .silent: return "speaker.slash"
        default: return "speaker.wave.2"
        }
    }

    var next: ShutterSoundProfile {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .leicaM }
        return all[(idx + 1) % all.count]
    }
}

/// 徕卡级声学快门与 CoreHaptics 精密触觉引擎
final class AcousticHapticEngine {
    static let shared = AcousticHapticEngine()

    private let audioQueue = DispatchQueue(label: "com.gs.guanzhen.acoustic", qos: .utility)
    private let stateLock = NSLock()
    private var hapticEngine: CHHapticEngine?
    private var players: [ShutterSoundProfile: AVAudioPlayer] = [:]
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let selectionGen = UISelectionFeedbackGenerator()

    var isHapticsEnabled: Bool = true

    private init() {
        // 全部移至后台异步预热，零阻塞主线程启动
        audioQueue.async { [weak self] in
            self?.setupHaptics()
            self?.prepareMechanicalShutterSounds()
        }
    }

    private func setupHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            try engine.start()
            stateLock.lock()
            self.hapticEngine = engine
            stateLock.unlock()
        } catch {}
    }

    /// 程序化合成高保真物理机械快门 PCM WAV 音频（无需外部版权音频，极低延迟）
    private func prepareMechanicalShutterSounds() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}

        var built: [ShutterSoundProfile: AVAudioPlayer] = [:]
        for profile in [ShutterSoundProfile.leicaM, .hasselblad, .contax] {
            let wavData = synthesizeMechanicalShutterWAV(profile: profile)
            if let player = try? AVAudioPlayer(data: wavData) {
                player.prepareToPlay()
                player.volume = 0.82
                built[profile] = player
            }
        }
        stateLock.lock()
        self.players = built
        stateLock.unlock()
    }

    func playShutter(profile: ShutterSoundProfile) {
        if isHapticsEnabled {
            playMechanicalShutterHaptic()
        }

        guard profile != .silent else { return }
        stateLock.lock()
        let player = players[profile]
        stateLock.unlock()
        guard let player else { return }
        player.currentTime = 0
        player.play()
    }

    func playDialTick() {
        guard isHapticsEnabled else { return }
        selectionGen.selectionChanged()
    }

    func playFocusLock() {
        guard isHapticsEnabled else { return }
        rigidImpact.impactOccurred(intensity: 0.65)
    }

    func playOptimalCue() {
        guard isHapticsEnabled else { return }
        lightImpact.impactOccurred(intensity: 0.72)
    }

    private func playMechanicalShutterHaptic() {
        stateLock.lock()
        let engine = hapticEngine
        stateLock.unlock()
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine else {
            rigidImpact.impactOccurred(intensity: 0.9)
            return
        }
        do {
            try engine.start()
            let firstCurtain = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.72)
                ],
                relativeTime: 0
            )
            let secondCurtain = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.48),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45)
                ],
                relativeTime: 0.045
            )
            let pattern = try CHHapticPattern(events: [firstCurtain, secondCurtain], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            rigidImpact.impactOccurred(intensity: 0.9)
        }
    }

    /// 声学物理建模合成：模拟前帘释放 + 阻尼机械共振 + 后帘闭合
    private func synthesizeMechanicalShutterWAV(profile: ShutterSoundProfile) -> Data {
        let sampleRate = 44100
        let duration: Double
        switch profile {
        case .leicaM: duration = 0.095
        case .hasselblad: duration = 0.135
        case .contax: duration = 0.085
        case .silent: duration = 0.01
        }

        let sampleCount = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: sampleCount)
        var rng: UInt64 = (profile == .leicaM ? 0x1A2B3C : (profile == .hasselblad ? 0x4D5E6F : 0x778899))

        func nextNoise() -> Double {
            rng = rng &* 6364136223846793005 &+ 1
            let val = Double((rng >> 33) & 0x7FFFFFFF) / Double(0x7FFFFFFF)
            return val * 2.0 - 1.0
        }

        var lp1 = 0.0
        for i in 0..<sampleCount {
            let t = Double(i) / Double(sampleRate)
            let n = nextNoise()
            var sig = 0.0

            switch profile {
            case .leicaM:
                // 徕卡布帘快门：沉稳丝滑、低频温暖双音节（前帘 0ms + 后帘 32ms）
                let env1 = exp(-t * 145.0)
                let env2 = t > 0.032 ? exp(-(t - 0.032) * 120.0) * 0.72 : 0.0
                lp1 = lp1 * 0.78 + n * 0.22
                let body = sin(2.0 * .pi * 165.0 * t) * env1 * 0.42 + sin(2.0 * .pi * 240.0 * t) * env2 * 0.30
                let cloth = lp1 * (env1 * 0.65 + env2 * 0.55)
                sig = (body + cloth) * 0.92

            case .hasselblad:
                // 哈苏中画幅镜间快门 + 反光板：厚重金属机械腔体共鸣
                let env1 = exp(-t * 85.0)
                let env2 = t > 0.048 ? exp(-(t - 0.048) * 95.0) * 0.85 : 0.0
                lp1 = lp1 * 0.65 + n * 0.35
                let thump = sin(2.0 * .pi * 115.0 * t) * env1 * 0.55 + sin(2.0 * .pi * 310.0 * t) * env2 * 0.32
                let metallic = sin(2.0 * .pi * 1420.0 * t) * exp(-t * 210.0) * 0.16
                sig = (thump + metallic + lp1 * (env1 * 0.50 + env2 * 0.48)) * 0.92

            case .contax:
                // 康泰时旁轴钛金属快门：极短、利落、微清脆高频
                let env1 = exp(-t * 195.0)
                let env2 = t > 0.022 ? exp(-(t - 0.022) * 180.0) * 0.78 : 0.0
                lp1 = lp1 * 0.48 + n * 0.52
                let click = sin(2.0 * .pi * 880.0 * t) * env1 * 0.28 + sin(2.0 * .pi * 1920.0 * t) * env2 * 0.18
                sig = (click + lp1 * (env1 * 0.62 + env2 * 0.52)) * 0.88

            case .silent:
                sig = 0.0
            }

            let clamped = max(-0.98, min(0.98, sig))
            samples[i] = Int16(clamped * 32767.0)
        }

        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private func encodeWAV(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        let dataSize = UInt32(samples.count * 2)
        let chunkSize = UInt32(36 + dataSize)
        let sr = UInt32(sampleRate)
        let byteRate = UInt32(sampleRate * 2)

        func appendUInt32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendUInt32(chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(1) // Mono
        appendUInt32(sr)
        appendUInt32(byteRate)
        appendUInt16(2) // Block align
        appendUInt16(16) // Bits per sample
        data.append(contentsOf: "data".utf8)
        appendUInt32(dataSize)
        samples.withUnsafeBufferPointer { buf in
            data.append(UnsafeBufferPointer(start: UnsafeRawPointer(buf.baseAddress)?.assumingMemoryBound(to: UInt8.self), count: Int(dataSize)))
        }
        return data
    }
}
