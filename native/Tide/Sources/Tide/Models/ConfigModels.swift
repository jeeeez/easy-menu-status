import Foundation

// MARK: - Enums

enum QuickCommandAction: String, CaseIterable, Codable, Identifiable {
    case browserWindow = "browser-window"
    case copyValue = "copy-value"
    case executeCommand = "execute-command"
    case openInBrowser = "open-in-browser"
    case openSettings = "open-settings"
    case quitApp = "quit-app"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .browserWindow: return L10n.t("action.browserWindow")
        case .copyValue: return L10n.t("action.copyValue")
        case .executeCommand: return L10n.t("action.executeCommand")
        case .openInBrowser: return L10n.t("action.openInBrowser")
        case .openSettings: return L10n.t("action.openSettings")
        case .quitApp: return L10n.t("action.quitApp")
        }
    }

    var shortActionLabel: String {
        switch self {
        case .browserWindow, .openInBrowser, .openSettings: return L10n.t("action.open")
        case .copyValue: return L10n.t("action.copy")
        case .executeCommand: return L10n.t("action.run")
        case .quitApp: return L10n.t("action.quit")
        }
    }
}

enum CountdownStyle: String, CaseIterable, Codable, Identifiable {
    case number
    case backgroundFill = "background-fill"
    case borderMarquee = "border-marquee"
    case bottomBar = "bottom-bar"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .number: return L10n.t("countdown.number")
        case .backgroundFill: return L10n.t("countdown.backgroundFill")
        case .borderMarquee: return L10n.t("countdown.borderMarquee")
        case .bottomBar: return L10n.t("countdown.bottomBar")
        }
    }
}

enum BuiltInThemeID: String, CaseIterable, Codable, Identifiable {
    case alfredClassic = "alfred-classic"
    case ulm
    case celadon
    case urushi

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .alfredClassic: return "Alfred Classic"
        case .ulm: return "Ulm"
        case .celadon: return "Celadon"
        case .urushi: return "Urushi"
        }
    }
}

// MARK: - Window Size

enum WindowSizeConfig: Codable, Equatable {
    case preset(String)
    case custom(width: Double, height: Double, x: Double?, y: Double?, fullscreen: Bool?)

    private enum CodingKeys: String, CodingKey {
        case width, height, x, y, fullscreen
    }

    init(from decoder: Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let preset = try? single.decode(String.self) {
            self = .preset(preset)
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self = .custom(
            width: try container.decodeIfPresent(Double.self, forKey: .width) ?? 1024,
            height: try container.decodeIfPresent(Double.self, forKey: .height) ?? 720,
            x: try container.decodeIfPresent(Double.self, forKey: .x),
            y: try container.decodeIfPresent(Double.self, forKey: .y),
            fullscreen: try container.decodeIfPresent(Bool.self, forKey: .fullscreen)
        )
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .preset(let name):
            var container = encoder.singleValueContainer()
            try container.encode(name)
        case .custom(let width, let height, let x, let y, let fullscreen):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(width, forKey: .width)
            try container.encode(height, forKey: .height)
            try container.encodeIfPresent(x, forKey: .x)
            try container.encodeIfPresent(y, forKey: .y)
            try container.encodeIfPresent(fullscreen, forKey: .fullscreen)
        }
    }
}

// MARK: - Browser Routing

struct BrowserProfileConfig: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var profileDirectory: String
    var path: String
}

struct DomainProfileConfig: Codable, Equatable, Identifiable {
    var id = UUID()
    var domains: [String]
    var profileId: String

    private enum CodingKeys: String, CodingKey {
        case domains, profileId
    }

    init(domains: [String], profileId: String) {
        self.domains = domains
        self.profileId = profileId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.domains = try container.decodeIfPresent([String].self, forKey: .domains) ?? []
        self.profileId = try container.decodeIfPresent(String.self, forKey: .profileId) ?? ""
    }
}

struct OpenInBrowserConfig: Codable, Equatable {
    var interceptSystemLinks: Bool?
    var registerAsDefaultBrowser: Bool?
    var profiles: [BrowserProfileConfig]?
    var domainProfiles: [DomainProfileConfig]?
    var defaultProfileId: String?

    init(
        interceptSystemLinks: Bool? = false,
        registerAsDefaultBrowser: Bool? = false,
        profiles: [BrowserProfileConfig]? = [],
        domainProfiles: [DomainProfileConfig]? = [],
        defaultProfileId: String? = ""
    ) {
        self.interceptSystemLinks = interceptSystemLinks
        self.registerAsDefaultBrowser = registerAsDefaultBrowser
        self.profiles = profiles
        self.domainProfiles = domainProfiles
        self.defaultProfileId = defaultProfileId
    }
}

// MARK: - App Search

struct AppSearchConfig: Codable, Equatable {
    var enabled: Bool?
    var blacklist: [String]?

    init(enabled: Bool? = true, blacklist: [String]? = []) {
        self.enabled = enabled
        self.blacklist = blacklist
    }
}

// MARK: - Tray Icon

struct TrayIconConfig: Codable, Equatable {
    var name: String
    var width: Double?
    var height: Double?
    var color: String?

    init(name: String = "", width: Double? = 16, height: Double? = 16, color: String? = nil) {
        self.name = name
        self.width = width
        self.height = height
        self.color = color
    }
}

enum TrayIconValue: Codable, Equatable {
    case string(String)
    case object(TrayIconConfig)

    var normalized: TrayIconConfig {
        switch self {
        case .string(let name): return TrayIconConfig(name: name, width: 16, height: 16, color: nil)
        case .object(let cfg):
            return TrayIconConfig(
                name: cfg.name,
                width: cfg.width ?? 16,
                height: cfg.height ?? 16,
                color: cfg.color
            )
        }
    }

    init(from decoder: Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let name = try? single.decode(String.self) {
            self = .string(name)
            return
        }
        self = .object(try single.decode(TrayIconConfig.self))
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .string(let name):
            var container = encoder.singleValueContainer()
            try container.encode(name)
        case .object(let cfg):
            var container = encoder.singleValueContainer()
            try container.encode(cfg)
        }
    }
}

// MARK: - Commands

struct QuickCommandEntry: Codable, Equatable, Identifiable {
    var uid = UUID()
    var name: String
    var label: String?
    var icon: String?
    var command: String?
    var aliases: [String]?
    var description: String?
    var action: QuickCommandAction
    var url: String?
    var openIn: String?
    var profileId: String?
    var size: WindowSizeConfig?
    var value: String?
    var requiresInput: Bool?
    var autoUpdateInterval: Int?
    var countdownStyle: CountdownStyle?

    var id: UUID { uid }

    private enum CodingKeys: String, CodingKey {
        case name, label, icon, command, aliases, description, action, url, openIn,
             profileId, size, value, requiresInput, autoUpdateInterval, countdownStyle
    }

    init(
        name: String,
        label: String? = "",
        icon: String? = nil,
        command: String? = nil,
        aliases: [String]? = [],
        description: String? = nil,
        action: QuickCommandAction,
        url: String? = nil,
        openIn: String? = nil,
        profileId: String? = nil,
        size: WindowSizeConfig? = nil,
        value: String? = nil,
        requiresInput: Bool? = false,
        autoUpdateInterval: Int? = nil,
        countdownStyle: CountdownStyle? = nil
    ) {
        self.name = name
        self.label = label
        self.icon = icon
        self.command = command
        self.aliases = aliases
        self.description = description
        self.action = action
        self.url = url
        self.openIn = openIn
        self.profileId = profileId
        self.size = size
        self.value = value
        self.requiresInput = requiresInput
        self.autoUpdateInterval = autoUpdateInterval
        self.countdownStyle = countdownStyle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        self.label = try container.decodeIfPresent(String.self, forKey: .label)
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon)
        self.command = try container.decodeIfPresent(String.self, forKey: .command)
        self.aliases = try container.decodeIfPresent([String].self, forKey: .aliases)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.openIn = try container.decodeIfPresent(String.self, forKey: .openIn)
        self.url = try container.decodeIfPresent(String.self, forKey: .url)
        self.profileId = try container.decodeIfPresent(String.self, forKey: .profileId)
        self.size = try container.decodeIfPresent(WindowSizeConfig.self, forKey: .size)
        self.value = try container.decodeIfPresent(String.self, forKey: .value)
        self.requiresInput = try container.decodeIfPresent(Bool.self, forKey: .requiresInput)
        self.autoUpdateInterval = try container.decodeIfPresent(Int.self, forKey: .autoUpdateInterval)
        if let rawStyle = try? container.decodeIfPresent(String.self, forKey: .countdownStyle) {
            self.countdownStyle = CountdownStyle(rawValue: rawStyle)
        } else {
            self.countdownStyle = nil
        }

        let rawAction = try container.decodeIfPresent(String.self, forKey: .action) ?? "open-in-browser"
        if rawAction == "web-search" {
            self.action = (self.openIn == "browser-window") ? .browserWindow : .openInBrowser
        } else {
            self.action = QuickCommandAction(rawValue: rawAction) ?? .openInBrowser
        }
    }

    var effectiveRequiresInput: Bool {
        if let requiresInput { return requiresInput }
        return action == .openInBrowser
    }

    var identifiers: [String] {
        ([name] + (aliases ?? [])).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
    }

    var dynamicLabelIntervalMs: Int {
        guard (label ?? "").contains("{{CommandValue}}"),
              let cmd = command, !cmd.trimmingCharacters(in: .whitespaces).isEmpty,
              let interval = autoUpdateInterval, interval > 0
        else { return 0 }
        return interval
    }

    static let builtInSettings = QuickCommandEntry(
        name: "Tide Settings",
        label: nil,
        aliases: ["settings", "tide", "preferences", "config"],
        description: "Tide preferences",
        action: .openSettings,
        requiresInput: false
    )
}

// MARK: - Root Config

struct LegacyThemeReference: Codable, Equatable {
    var extends: String?
}

struct QuickCommandConfig: Codable, Equatable {
    var enabled: Bool?
    var shortcut: String?
    var defaultCommand: String?
    var theme: String?
    var themes: [String: LegacyThemeReference]?
    var countdownStyle: CountdownStyle?
    var commands: [QuickCommandEntry]?
    var appSearch: AppSearchConfig?
    var openInBrowser: OpenInBrowserConfig?

    init(
        enabled: Bool? = true,
        shortcut: String? = "CommandOrControl+Shift+Space",
        defaultCommand: String? = "",
        theme: String? = BuiltInThemeID.alfredClassic.rawValue,
        themes: [String: LegacyThemeReference]? = nil,
        countdownStyle: CountdownStyle? = .number,
        commands: [QuickCommandEntry]? = [],
        appSearch: AppSearchConfig? = AppSearchConfig(),
        openInBrowser: OpenInBrowserConfig? = OpenInBrowserConfig()
    ) {
        self.enabled = enabled
        self.shortcut = shortcut
        self.defaultCommand = defaultCommand
        self.theme = theme
        self.themes = themes
        self.countdownStyle = countdownStyle
        self.commands = commands
        self.appSearch = appSearch
        self.openInBrowser = openInBrowser
    }

    var resolvedThemeID: BuiltInThemeID {
        let name = (theme ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let builtIn = BuiltInThemeID(rawValue: name) {
            return builtIn
        }
        if let extends = themes?[name]?.extends,
           let base = BuiltInThemeID(rawValue: extends)
        {
            return base
        }
        return .alfredClassic
    }
}

struct TideConfig: Codable, Equatable {
    var icon: TrayIconValue?
    var title: String?
    var description: String?
    var language: String?
    var quickCommand: QuickCommandConfig?

    init(
        icon: TrayIconValue? = nil,
        title: String? = "Tide",
        description: String? = "",
        language: String? = AppLanguage.en.rawValue,
        quickCommand: QuickCommandConfig? = QuickCommandConfig()
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.language = language
        self.quickCommand = quickCommand
    }

    static var defaultConfigPath: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("tide.config.json")
    }

    static var legacyConfigPath: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("easy-tray.config.json")
    }

    static func stripJSONComments(_ input: String) -> String {
        var result = ""
        result.reserveCapacity(input.count)
        let chars = Array(input)
        var i = 0
        var inString = false
        var escaped = false

        while i < chars.count {
            let c = chars[i]
            if inString {
                result.append(c)
                if escaped {
                    escaped = false
                } else if c == "\\" {
                    escaped = true
                } else if c == "\"" {
                    inString = false
                }
                i += 1
            } else if c == "\"" {
                inString = true
                result.append(c)
                i += 1
            } else if c == "/", i + 1 < chars.count, chars[i + 1] == "/" {
                i += 2
                while i < chars.count && chars[i] != "\n" {
                    i += 1
                }
            } else if c == "/", i + 1 < chars.count, chars[i + 1] == "*" {
                i += 2
                while i + 1 < chars.count && !(chars[i] == "*" && chars[i + 1] == "/") {
                    i += 1
                }
                i += 2
            } else {
                result.append(c)
                i += 1
            }
        }

        // Remove trailing commas before } or ]
        let pattern = #",\s*([}\]])"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(result.startIndex..<result.endIndex, in: result)
            return regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "$1")
        }
        return result
    }

    static func load(from url: URL = defaultConfigPath) throws -> (config: TideConfig, rawText: String) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) && fm.fileExists(atPath: legacyConfigPath.path) {
            try? fm.copyItem(at: legacyConfigPath, to: url)
        }
        guard fm.fileExists(atPath: url.path) else {
            return (TideConfig(), "")
        }
        let rawText = try String(contentsOf: url, encoding: .utf8)
        let stripped = stripJSONComments(rawText)
        let data = Data(stripped.utf8)
        let decoded = try JSONDecoder().decode(TideConfig.self, from: data)
        return (decoded, rawText)
    }

    func save(to url: URL = defaultConfigPath) throws -> String {
        let fm = FileManager.default
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(self)
        guard let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "TideConfig", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode config"])
        }
        let finalText = text + "\n"
        let backupURL = url.appendingPathExtension("bak")
        let tempURL = url.appendingPathExtension("tmp")

        if fm.fileExists(atPath: url.path) {
            try? fm.removeItem(at: backupURL)
            try? fm.copyItem(at: url, to: backupURL)
        }
        try finalText.write(to: tempURL, atomically: false, encoding: .utf8)
        if fm.fileExists(atPath: url.path) {
            _ = try fm.replaceItemAt(url, withItemAt: tempURL)
        } else {
            try fm.moveItem(at: tempURL, to: url)
        }
        return finalText
    }
}
