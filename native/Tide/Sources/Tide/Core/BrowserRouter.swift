import AppKit
import CoreServices
import Foundation

enum BrowserRouter {
    static let urlProtocols = ["http", "https"]

    static func isBrowserURLInput(_ input: String) -> Bool {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            return false
        }
        if value.hasPrefix("~/") || value.hasPrefix("/") {
            return true
        }
        let lower = value.lowercased()
        let hasProtocol = lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("file://")
        if !hasProtocol && value.contains("@") {
            return false
        }
        guard let parsed = URL(string: hasProtocol ? value : "https://\(value)"),
              let scheme = parsed.scheme?.lowercased(),
              ["http", "https", "file"].contains(scheme)
        else { return false }

        if scheme == "file" {
            return !parsed.path.isEmpty
        }
        guard let host = parsed.host?.lowercased(), !host.isEmpty else { return false }
        if hasProtocol { return true }
        return host == "localhost" || host.contains(".") || host.range(of: #"^\d{1,3}(\.\d{1,3}){3}$"#, options: .regularExpression) != nil
    }

    static func normalizeInputURL(_ input: String) throws -> URL {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let expanded = expandHomePath(trimmed)
        if expanded.hasPrefix("/") {
            return URL(fileURLWithPath: expanded)
        }
        let hasScheme = trimmed.range(of: #"^[a-z][a-z\d+\-.]*://"#, options: [.regularExpression, .caseInsensitive]) != nil
        guard let url = URL(string: hasScheme ? trimmed : "https://\(trimmed)"),
              let scheme = url.scheme?.lowercased(),
              ["http", "https", "file"].contains(scheme)
        else {
            throw NSError(domain: "BrowserRouter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unsupported URL: \(input)"])
        }
        return url
    }

    static func expandHomePath(_ path: String) -> String {
        if path.hasPrefix("~/") {
            return FileManager.default.homeDirectoryForCurrentUser.path + String(path.dropFirst())
        }
        return path
    }

    static func domainMatches(hostname: String, pattern: String) -> Bool {
        let host = hostname.lowercased()
        let normalized = pattern.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized.hasPrefix("*.") {
            let suffix = String(normalized.dropFirst(2))
            return host == suffix || host.hasSuffix(".\(suffix)")
        }
        return host == normalized
    }

    static func resolveProfile(hostname: String, config: OpenInBrowserConfig, overrideId: String? = nil) throws -> BrowserProfileConfig {
        let profiles = config.profiles ?? []
        let trimmedOverride = overrideId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let matchedRule: DomainProfileConfig? = trimmedOverride.isEmpty
            ? config.domainProfiles?.first { rule in
                rule.domains.contains { domainMatches(hostname: hostname, pattern: $0) }
            }
            : nil

        let profileId = !trimmedOverride.isEmpty
            ? trimmedOverride
            : (matchedRule?.profileId ?? config.defaultProfileId ?? profiles.first?.id ?? "")

        guard !profileId.isEmpty else {
            throw NSError(domain: "BrowserRouter", code: 2, userInfo: [NSLocalizedDescriptionKey: "No browser profile configured"])
        }
        guard let profile = profiles.first(where: { $0.id.lowercased() == profileId.lowercased() }) else {
            throw NSError(domain: "BrowserRouter", code: 3, userInfo: [NSLocalizedDescriptionKey: "Browser profile '\(profileId)' is not configured"])
        }
        guard !profile.path.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw NSError(domain: "BrowserRouter", code: 4, userInfo: [NSLocalizedDescriptionKey: "Browser path is missing for '\(profile.name)'"])
        }
        return profile
    }

    static func openURL(_ input: String, config: OpenInBrowserConfig, sourceName: String, profileIdOverride: String? = nil) throws {
        let url = try normalizeInputURL(input)
        let hostname = url.host ?? ""
        let profile = try resolveProfile(hostname: hostname, config: config, overrideId: profileIdOverride)
        let executablePath = expandHomePath(profile.path.trimmingCharacters(in: .whitespaces))
        let profileDir = profile.profileDirectory.trimmingCharacters(in: .whitespaces)
        let family = BrowserDiscovery.family(forExecutablePath: executablePath)

        Logger.info("Browser route '\(sourceName)': \(hostname.isEmpty ? "local file" : hostname) -> \(profile.name) (\(family))")

        if family == .safari || family == .other {
            if let appPath = BrowserDiscovery.appPath(fromExecutablePath: executablePath) {
                let appURL = URL(fileURLWithPath: appPath)
                let openConfig = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: openConfig) { _, error in
                    if let error {
                        Logger.error("Open browser failed: \(error.localizedDescription)")
                    }
                }
                return
            }
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        if family == .firefox && !profileDir.isEmpty {
            process.arguments = ["-P", profileDir, url.absoluteString]
        } else if !profileDir.isEmpty {
            process.arguments = ["--profile-directory=\(profileDir)", url.absoluteString]
        } else {
            process.arguments = [url.absoluteString]
        }
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    static func syncDefaultProtocolClients(config: OpenInBrowserConfig) {
        let shouldRegister = (config.interceptSystemLinks ?? false) && (config.registerAsDefaultBrowser ?? false)
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        guard shouldRegister else { return }

        for scheme in urlProtocols {
            if let testURL = URL(string: "\(scheme)://example.com"),
               let appURL = NSWorkspace.shared.urlForApplication(toOpen: testURL),
               let currentBundle = Bundle(url: appURL)?.bundleIdentifier,
               currentBundle.lowercased() == bundleID.lowercased()
            {
                continue
            }
            let status = LSSetDefaultHandlerForURLScheme(scheme as CFString, bundleID as CFString)
            Logger.info("Register default \(scheme) handler status=\(status)")
        }
    }
}
