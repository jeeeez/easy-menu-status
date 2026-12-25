import AppKit
import Foundation

struct DiscoveredBrowserProfile: Identifiable, Equatable, Hashable {
    var id: String { directory }
    let directory: String
    let displayName: String
    let email: String

    var pickerLabel: String {
        if displayName.isEmpty || displayName == directory {
            return directory
        }
        return "\(displayName) (\(directory))"
    }
}

struct InstalledBrowser: Identifiable, Equatable, Hashable {
    var id: String { executablePath }
    let name: String
    let appPath: String
    let executablePath: String
    let bundleID: String
    let family: BrowserFamily

    var supportsProfiles: Bool {
        family == .chromium || family == .firefox
    }
}

enum BrowserFamily: Equatable, Hashable {
    case chromium
    case firefox
    case safari
    case other
}

enum BrowserProfileHealth: Equatable {
    case available
    case browserMissing(String)
    case profileMissing(String)

    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    var badgeText: String? {
        switch self {
        case .available: return nil
        case .browserMissing: return "Browser missing"
        case .profileMissing: return "Profile missing"
        }
    }

    var detailText: String? {
        switch self {
        case .available: return nil
        case .browserMissing(let msg), .profileMissing(let msg): return msg
        }
    }
}

enum BrowserDiscovery {
    private struct KnownBrowserSpec {
        let bundleID: String
        let family: BrowserFamily
        let localStateRelativePath: String?
    }

    private static let knownBrowsers: [KnownBrowserSpec] = [
        KnownBrowserSpec(bundleID: "com.google.Chrome", family: .chromium, localStateRelativePath: "Google/Chrome/Local State"),
        KnownBrowserSpec(bundleID: "com.google.Chrome.canary", family: .chromium, localStateRelativePath: "Google/Chrome Canary/Local State"),
        KnownBrowserSpec(bundleID: "org.chromium.Chromium", family: .chromium, localStateRelativePath: "Chromium/Local State"),
        KnownBrowserSpec(bundleID: "com.microsoft.edgemac", family: .chromium, localStateRelativePath: "Microsoft Edge/Local State"),
        KnownBrowserSpec(bundleID: "com.brave.Browser", family: .chromium, localStateRelativePath: "BraveSoftware/Brave-Browser/Local State"),
        KnownBrowserSpec(bundleID: "company.thebrowser.Browser", family: .chromium, localStateRelativePath: "Arc/User Data/Local State"),
        KnownBrowserSpec(bundleID: "company.thebrowser.dia", family: .chromium, localStateRelativePath: "Dia/User Data/Local State"),
        KnownBrowserSpec(bundleID: "com.vivaldi.Vivaldi", family: .chromium, localStateRelativePath: "Vivaldi/Local State"),
        KnownBrowserSpec(bundleID: "com.operasoftware.Opera", family: .chromium, localStateRelativePath: "com.operasoftware.Opera/Local State"),
        KnownBrowserSpec(bundleID: "org.mozilla.firefox", family: .firefox, localStateRelativePath: nil),
        KnownBrowserSpec(bundleID: "com.apple.Safari", family: .safari, localStateRelativePath: nil),
    ]

    static func appPath(fromExecutablePath executablePath: String) -> String? {
        let expanded = BrowserRouter.expandHomePath(executablePath)
        if let range = expanded.range(of: ".app/Contents/MacOS/") {
            return String(expanded[..<range.lowerBound]) + ".app"
        }
        if expanded.hasSuffix(".app") {
            return expanded
        }
        return nil
    }

    static func family(forExecutablePath executablePath: String) -> BrowserFamily {
        guard let appPath = appPath(fromExecutablePath: executablePath),
              let bundle = Bundle(path: appPath),
              let bid = bundle.bundleIdentifier
        else {
            if executablePath.lowercased().contains("safari") { return .safari }
            if executablePath.lowercased().contains("firefox") { return .firefox }
            return .chromium
        }
        return knownBrowsers.first { $0.bundleID.lowercased() == bid.lowercased() }?.family ?? .other
    }

    static func discoverInstalledBrowsers() -> [InstalledBrowser] {
        var found: [InstalledBrowser] = []
        var seenExec = Set<String>()
        let fm = FileManager.default
        let selfBundleID = Bundle.main.bundleIdentifier?.lowercased()

        func appendBrowser(from appURL: URL, knownSpec: KnownBrowserSpec?) {
            guard let bundle = Bundle(url: appURL),
                  let execName = bundle.infoDictionary?["CFBundleExecutable"] as? String
            else { return }

            let bid = (bundle.bundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let selfBundleID, !bid.isEmpty, bid.lowercased() == selfBundleID {
                return
            }

            let execPath = appURL.appendingPathComponent("Contents/MacOS/\(execName)").path
            guard fm.fileExists(atPath: execPath), seenExec.insert(execPath).inserted else { return }

            let displayName = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
                ?? (bundle.infoDictionary?["CFBundleName"] as? String)
                ?? appURL.deletingPathExtension().lastPathComponent
            let resolvedSpec = knownSpec ?? knownBrowsers.first { $0.bundleID.lowercased() == bid.lowercased() }

            found.append(InstalledBrowser(
                name: displayName,
                appPath: appURL.path,
                executablePath: execPath,
                bundleID: bid,
                family: resolvedSpec?.family ?? .other
            ))
        }

        // 1. Known browsers first (preserves priority order & profile metadata)
        for spec in knownBrowsers {
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: spec.bundleID) {
                appendBrowser(from: appURL, knownSpec: spec)
            }
        }

        // 2. Dynamically discover any other https handler registered on macOS
        if let httpsURL = URL(string: "https://example.com") {
            let systemHandlers = NSWorkspace.shared.urlsForApplications(toOpen: httpsURL)
            for appURL in systemHandlers {
                appendBrowser(from: appURL, knownSpec: nil)
            }
        }

        return found
    }

    static func discoverProfiles(for browser: InstalledBrowser) -> [DiscoveredBrowserProfile] {
        switch browser.family {
        case .chromium:
            guard let spec = knownBrowsers.first(where: { $0.bundleID.lowercased() == browser.bundleID.lowercased() }),
                  let relPath = spec.localStateRelativePath
            else { return [] }
            return readChromiumProfiles(relativePath: relPath)
        case .firefox:
            return readFirefoxProfiles()
        case .safari, .other:
            return []
        }
    }

    private static func readChromiumProfiles(relativePath: String) -> [DiscoveredBrowserProfile] {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let localStateURL = appSupport.appendingPathComponent(relativePath)
        guard let data = try? Data(contentsOf: localStateURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profileDict = json["profile"] as? [String: Any],
              let infoCache = profileDict["info_cache"] as? [String: [String: Any]]
        else { return [] }

        return infoCache.compactMap { key, info in
            let name = (info["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let email = (info["user_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return DiscoveredBrowserProfile(directory: key, displayName: name, email: email)
        }
        .sorted { $0.directory.localizedStandardCompare($1.directory) == .orderedAscending }
    }

    private static func readFirefoxProfiles() -> [DiscoveredBrowserProfile] {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let iniURL = appSupport.appendingPathComponent("Firefox/profiles.ini")
        guard let content = try? String(contentsOf: iniURL, encoding: .utf8) else { return [] }

        var profiles: [DiscoveredBrowserProfile] = []
        var inProfileSection = false
        var currentName = ""

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") && line.hasSuffix("]") {
                if inProfileSection && !currentName.isEmpty {
                    profiles.append(DiscoveredBrowserProfile(directory: currentName, displayName: currentName, email: ""))
                }
                inProfileSection = line.lowercased().hasPrefix("[profile")
                currentName = ""
            } else if inProfileSection && line.lowercased().hasPrefix("name=") {
                currentName = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            }
        }
        if inProfileSection && !currentName.isEmpty {
            profiles.append(DiscoveredBrowserProfile(directory: currentName, displayName: currentName, email: ""))
        }
        return profiles
    }

    static func validateProfile(
        _ profile: BrowserProfileConfig,
        installedBrowsers: [InstalledBrowser]? = nil
    ) -> BrowserProfileHealth {
        let execPath = BrowserRouter.expandHomePath(profile.path.trimmingCharacters(in: .whitespaces))
        guard !execPath.isEmpty, FileManager.default.fileExists(atPath: execPath) else {
            return .browserMissing("Executable not found at \(profile.path)")
        }

        let browsers = installedBrowsers ?? discoverInstalledBrowsers()
        let dir = profile.profileDirectory.trimmingCharacters(in: .whitespaces)
        if let matchedBrowser = browsers.first(where: { $0.executablePath == execPath }) {
            if matchedBrowser.supportsProfiles && !dir.isEmpty {
                let discovered = discoverProfiles(for: matchedBrowser)
                if !discovered.isEmpty && !discovered.contains(where: { $0.directory == dir }) {
                    return .profileMissing("Profile '\(dir)' was not found in \(matchedBrowser.name).")
                }
            }
        } else {
            let fam = family(forExecutablePath: execPath)
            if fam == .chromium && !dir.isEmpty {
                if let appPath = appPath(fromExecutablePath: execPath),
                   !FileManager.default.fileExists(atPath: appPath)
                {
                    return .browserMissing("Application not found at \(appPath)")
                }
            }
        }

        return .available
    }
}
