import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case en
    case zhHans = "zh-Hans"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .zhHans: return "简体中文"
        }
    }

    static func resolve(_ raw: String?) -> AppLanguage {
        guard let raw, let lang = AppLanguage(rawValue: raw) else {
            return .en
        }
        return lang
    }
}

final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    @Published var language: AppLanguage = .en

    private var activeTable: [String: String] {
        switch language {
        case .en: return LocaleEN.strings
        case .zhHans: return LocaleZHHans.strings
        }
    }

    func setLanguage(_ lang: AppLanguage) {
        if language != lang {
            language = lang
        }
    }

    func text(_ key: String) -> String {
        activeTable[key] ?? LocaleEN.strings[key] ?? key
    }

    func format(_ key: String, _ args: CVarArg...) -> String {
        let template = text(key)
        return String(format: template, arguments: args)
    }
}

enum L10n {
    static func t(_ key: String) -> String {
        LocalizationManager.shared.text(key)
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        let template = LocalizationManager.shared.text(key)
        return String(format: template, arguments: args)
    }
}
