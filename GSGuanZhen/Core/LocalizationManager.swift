import Foundation
import SwiftUI

/// 原生全球多语言引擎：支持 简体中文（GS 观帧）/ English（GS Frame）/ 日本語（GS 観フレーム）
enum AppLanguage: String, CaseIterable, Identifiable {
    case system = "system"
    case zhHans = "zh"
    case en = "en"
    case ja = "ja"

    var id: String { rawValue }

    var displayLabel: String {
        switch self {
        case .system: return "Auto"
        case .zhHans: return "中文"
        case .en: return "EN"
        case .ja: return "日本語"
        }
    }

    var resolved: ResolvedLanguage {
        switch self {
        case .zhHans: return .zh
        case .en: return .en
        case .ja: return .ja
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh"
            if preferred.hasPrefix("ja") { return .ja }
            if preferred.hasPrefix("zh") { return .zh }
            return .en
        }
    }
}

enum ResolvedLanguage {
    case zh, en, ja
}

final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    @Published var selectedLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: "gs_app_language")
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: "gs_app_language") ?? AppLanguage.system.rawValue
        self.selectedLanguage = AppLanguage(rawValue: saved) ?? .system
    }

    var lang: ResolvedLanguage {
        selectedLanguage.resolved
    }

    var brandName: String {
        switch lang {
        case .zh: return "GS 观帧"
        case .en: return "GS Frame"
        case .ja: return "GS 観フレーム"
        }
    }

    var watermarkBrand: String {
        switch lang {
        case .zh: return "GS 观帧 · FRAME"
        case .en: return "GS FRAME"
        case .ja: return "GS 観フレーム · FRAME"
        }
    }

    func t(_ zh: String, en: String, ja: String) -> String {
        switch lang {
        case .zh: return zh
        case .en: return en
        case .ja: return ja
        }
    }

    func cycleLanguage() {
        switch selectedLanguage {
        case .system: selectedLanguage = .zhHans
        case .zhHans: selectedLanguage = .en
        case .en: selectedLanguage = .ja
        case .ja: selectedLanguage = .system
        }
    }
}
