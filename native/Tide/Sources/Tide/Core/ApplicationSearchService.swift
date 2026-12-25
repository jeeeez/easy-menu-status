import AppKit
import Foundation

struct IndexedApplication: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
}

struct ApplicationSearchResult: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let score: Int
    let matchRanges: [TextMatchRange]
}

final class ApplicationSearchService: @unchecked Sendable {
    static let shared = ApplicationSearchService()

    private let roots: [URL] = [
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
        URL(fileURLWithPath: "/Applications"),
        URL(fileURLWithPath: "/System/Applications"),
    ]
    private let additionalApps: [IndexedApplication] = [
        IndexedApplication(name: "Finder", path: "/System/Library/CoreServices/Finder.app"),
    ]
    private let maxDepth = 3
    private let indexTTL: TimeInterval = 300

    private var applications: [IndexedApplication] = []
    private var indexedAt: Date = .distantPast
    private var iconCache: [String: NSImage] = [:]
    private let iconLock = NSLock()
    private let queue = DispatchQueue(label: "com.jeffli.tide.appsearch")

    static func normalizeText(_ value: String) -> String {
        value.decomposedStringWithCompatibilityMapping
            .unicodeScalars
            .filter { !$0.properties.isDefaultIgnorableCodePoint && $0.properties.generalCategory != .nonspacingMark }
            .map(String.init)
            .joined()
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isBlocked(app: IndexedApplication, blacklist: [String]) -> Bool {
        guard !blacklist.isEmpty else { return false }
        let normalizedName = normalizeText(app.name)
        let lowerPath = app.path.lowercased()
        return blacklist.contains { entry in
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return false }
            let normalizedEntry = normalizeText(trimmed)
            let lowerEntry = trimmed.lowercased()
            return (!normalizedEntry.isEmpty && normalizedName == normalizedEntry)
                || lowerPath == lowerEntry
                || lowerPath.hasSuffix("/\(lowerEntry)")
        }
    }

    func warm() {
        queue.async {
            let apps = self.loadApplicationsLocked(force: false)
            Logger.info("Application index ready: \(apps.count) apps")
        }
    }

    func listAll(forceRefresh: Bool = false) async -> [IndexedApplication] {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.loadApplicationsLocked(force: forceRefresh))
            }
        }
    }

    func icon(for path: String) -> NSImage {
        iconLock.lock()
        if let cached = iconCache[path] {
            iconLock.unlock()
            return cached
        }
        iconLock.unlock()

        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: 36, height: 36)
        iconLock.lock()
        iconCache[path] = img
        iconLock.unlock()
        return img
    }

    func preloadIcons(for apps: [IndexedApplication]) async {
        await withCheckedContinuation { continuation in
            queue.async {
                for app in apps {
                    _ = self.icon(for: app.path)
                }
                continuation.resume()
            }
        }
    }

    func search(query: String, limit: Int, blacklist: [String]) async -> [ApplicationSearchResult] {
        let normalizedQuery = Self.normalizeText(query)
        guard !normalizedQuery.isEmpty else { return [] }
        let apps = await listAll()

        var results: [ApplicationSearchResult] = []
        for app in apps where !Self.isBlocked(app: app, blacklist: blacklist) {
            let (score, ranges) = matchScore(name: app.name, query: normalizedQuery)
            if score > 0 {
                results.append(ApplicationSearchResult(name: app.name, path: app.path, score: score, matchRanges: ranges))
            }
        }
        results.sort {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        return Array(results.prefix(max(1, limit)))
    }

    func open(path: String) throws {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            throw NSError(domain: "ApplicationSearch", code: 1, userInfo: [NSLocalizedDescriptionKey: "Application not found"])
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error {
                Logger.error("Open application failed: \(error.localizedDescription)")
            }
        }
    }

    private func loadApplicationsLocked(force: Bool) -> [IndexedApplication] {
        if !force && !applications.isEmpty && Date().timeIntervalSince(indexedAt) < indexTTL {
            return applications
        }
        var found: [IndexedApplication] = []
        for root in roots {
            scan(directory: root, depth: 0, into: &found)
        }
        found.append(contentsOf: additionalApps)

        var seen = Set<String>()
        applications = found
            .filter { app in
                let key = Self.normalizeText(app.name)
                if seen.contains(key) { return false }
                seen.insert(key)
                return true
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        indexedAt = Date()
        return applications
    }

    private func scan(directory: URL, depth: Int, into results: inout [IndexedApplication]) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [.skipsHiddenFiles]) else {
            return
        }
        for url in entries {
            let name = url.lastPathComponent
            if name.lowercased().hasSuffix(".app") {
                let displayName = String(name.dropLast(4))
                results.append(IndexedApplication(name: displayName, path: url.path))
                continue
            }
            if depth < maxDepth {
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
                if values?.isDirectory == true {
                    scan(directory: url, depth: depth + 1, into: &results)
                }
            }
        }
    }

    private func matchScore(name: String, query: String) -> (Int, [TextMatchRange]) {
        let lowerName = name.lowercased()
        let normName = Self.normalizeText(name)
        if normName == query {
            return (990, [TextMatchRange(start: 0, end: name.count)])
        }
        if normName.hasPrefix(query) {
            return (860, [TextMatchRange(start: 0, end: min(name.count, query.count))])
        }

        let words = name.split(whereSeparator: { " ._:/-".contains($0) })
        if let word = words.first(where: { Self.normalizeText(String($0)).hasPrefix(query) }) {
            let start = name.distance(from: name.startIndex, to: word.startIndex)
            return (820, [TextMatchRange(start: start, end: start + min(word.count, query.count))])
        }

        let initials = words.compactMap { $0.first }.map { String($0) }.joined().lowercased()
        if query.count > 1 && initials.hasPrefix(query) {
            let ranges = words.prefix(query.count).map { w -> TextMatchRange in
                let s = name.distance(from: name.startIndex, to: w.startIndex)
                return TextMatchRange(start: s, end: s + 1)
            }
            return (780, ranges)
        }

        if let range = lowerName.range(of: query) {
            let s = lowerName.distance(from: lowerName.startIndex, to: range.lowerBound)
            let e = lowerName.distance(from: lowerName.startIndex, to: range.upperBound)
            return (620, [TextMatchRange(start: s, end: e)])
        }

        let compact = words.joined().lowercased()
        if compact.contains(query) {
            return (580, [])
        }
        return (0, [])
    }
}
