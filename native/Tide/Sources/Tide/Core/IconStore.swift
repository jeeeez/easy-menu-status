import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension NSColor {
    static func fromHex(_ raw: String?) -> NSColor? {
        guard var hex = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !hex.isEmpty else {
            return nil
        }
        if hex.hasPrefix("#") { hex.removeFirst() }
        if hex.count == 3 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else {
            return nil
        }
        return NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255.0,
            green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    var hexString: String {
        guard let srgb = usingColorSpace(.sRGB) else { return "#FFFFFF" }
        let r = Int(round(max(0, min(1, srgb.redComponent)) * 255))
        let g = Int(round(max(0, min(1, srgb.greenComponent)) * 255))
        let b = Int(round(max(0, min(1, srgb.blueComponent)) * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

enum IconStore {
    static let builtInNames = [
        "cat",
        "flame",
        "snowflake",
        "figure.run.circle.fill",
        "wave",
        "anchor",
        "compass",
        "bolt",
        "sparkle",
        "terminal",
        "command",
        "moon",
        "sun",
        "leaf",
        "coffee",
        "orbit",
    ]

    static var persistentDir: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Tide/icons", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var legacyPersistentDir: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("easy-menu-status/icons", isDirectory: true)
    }

    static var bundledIconsDir: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("icons", isDirectory: true)
    }

    private static var cache: [String: NSImage] = [:]
    private static var missingKeys: Set<String> = []
    private static let lock = NSLock()

    static func clearCache() {
        lock.lock()
        cache.removeAll()
        missingKeys.removeAll()
        lock.unlock()
    }

    static func isBuiltInIcon(_ rawName: String?) -> Bool {
        guard let rawName else { return false }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        return builtInNames.contains(name)
    }

    static func loadIcon(
        named rawName: String?,
        size: NSSize = NSSize(width: 64, height: 64),
        tintColor: NSColor? = nil
    ) -> NSImage? {
        guard let rawName else { return nil }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }

        let shouldTint = tintColor != nil && isBuiltInIcon(name)
        let tintKey = shouldTint ? tintColor!.description : "none"
        let key = "\(name)@\(Int(size.width))x\(Int(size.height))#\(tintKey)"
        lock.lock()
        if let cached = cache[key] {
            lock.unlock()
            return cached
        }
        if missingKeys.contains(key) {
            lock.unlock()
            return nil
        }
        lock.unlock()

        let fm = FileManager.default
        var candidateURLs: [URL] = []

        if name.hasPrefix("~/") || name.hasPrefix("/") {
            candidateURLs.append(URL(fileURLWithPath: BrowserRouter.expandHomePath(name)))
        } else {
            candidateURLs.append(persistentDir.appendingPathComponent(name))
            candidateURLs.append(legacyPersistentDir.appendingPathComponent(name))
            if let bundled = bundledIconsDir {
                candidateURLs.append(bundled.appendingPathComponent(name))
                candidateURLs.append(bundled.appendingPathComponent("\(name).svg"))
                candidateURLs.append(bundled.appendingPathComponent("\(name).png"))
            }
        }

        var loaded: NSImage?
        for url in candidateURLs where fm.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                let sized = resized(img, to: size)
                loaded = (shouldTint && tintColor != nil) ? tinted(sized, with: tintColor!) : sized
                break
            }
        }

        lock.lock()
        if let loaded {
            cache[key] = loaded
        } else {
            missingKeys.insert(key)
        }
        lock.unlock()
        return loaded
    }

    static func tinted(_ image: NSImage, with color: NSColor) -> NSImage {
        let result = NSImage(size: image.size)
        result.lockFocus()
        let rect = NSRect(origin: .zero, size: image.size)
        image.draw(in: rect)
        color.set()
        rect.fill(using: .sourceAtop)
        result.unlockFocus()
        result.isTemplate = false
        return result
    }

    static func resized(_ image: NSImage, to size: NSSize) -> NSImage {
        let target = NSImage(size: size)
        target.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        let srcSize = image.size
        if srcSize.width > 0 && srcSize.height > 0 {
            let ratio = min(size.width / srcSize.width, size.height / srcSize.height)
            let w = srcSize.width * ratio
            let h = srcSize.height * ratio
            let rect = NSRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
            image.draw(in: rect, from: NSRect(origin: .zero, size: srcSize), operation: .sourceOver, fraction: 1.0)
        } else {
            image.draw(in: NSRect(origin: .zero, size: size))
        }
        target.unlockFocus()
        return target
    }

    static func listLocalIcons() -> [String] {
        let fm = FileManager.default
        let exts: Set<String> = ["png", "jpg", "jpeg", "svg", "webp", "gif", "icns", "tiff"]
        guard let entries = try? fm.contentsOfDirectory(at: persistentDir, includingPropertiesForKeys: nil) else {
            return []
        }
        return entries
            .filter { exts.contains($0.pathExtension.lowercased()) }
            .map(\.lastPathComponent)
            .sorted()
    }

    static func importFromFile(_ sourceURL: URL) throws -> String {
        let base = sourceURL.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: #"[^a-zA-Z0-9_-]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension.lowercased()
        let suffix = UUID().uuidString.prefix(8).lowercased()
        let fileName = "\(base.isEmpty ? "icon" : base)-\(suffix).\(ext)"
        let destURL = persistentDir.appendingPathComponent(fileName)
        try FileManager.default.copyItem(at: sourceURL, to: destURL)
        clearCache()
        return fileName
    }

    static func hasClipboardImage() -> Bool {
        let pb = NSPasteboard.general
        return pb.canReadItem(withDataConformingToTypes: [
            UTType.image.identifier,
            NSPasteboard.PasteboardType.png.rawValue,
            NSPasteboard.PasteboardType.tiff.rawValue,
        ])
    }

    static func importFromClipboard() throws -> String {
        let pb = NSPasteboard.general
        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:])
        {
            let fileName = "clipboard-\(UUID().uuidString.prefix(8).lowercased()).png"
            let destURL = persistentDir.appendingPathComponent(fileName)
            try png.write(to: destURL, options: .atomic)
            clearCache()
            return fileName
        }
        throw NSError(domain: "IconStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "No image found in clipboard."])
    }

    static func deleteLocalIcon(_ fileName: String) throws {
        let target = persistentDir.appendingPathComponent(fileName)
        try FileManager.default.removeItem(at: target)
        clearCache()
    }

    static func renameLocalIcon(from oldName: String, to rawNewName: String) throws -> String {
        let fm = FileManager.default
        let sourceURL = persistentDir.appendingPathComponent(oldName)
        guard fm.fileExists(atPath: sourceURL.path) else {
            throw NSError(domain: "IconStore", code: 2, userInfo: [NSLocalizedDescriptionKey: "Icon file not found."])
        }

        let trimmed = rawNewName.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitized = trimmed
            .replacingOccurrences(of: #"[/\\:]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty else {
            throw NSError(domain: "IconStore", code: 3, userInfo: [NSLocalizedDescriptionKey: "Icon name cannot be empty."])
        }

        let originalExt = sourceURL.pathExtension
        let newBase = (sanitized as NSString).deletingPathExtension
        let enteredExt = (sanitized as NSString).pathExtension
        let finalExt = enteredExt.isEmpty ? originalExt : enteredExt
        let finalName = finalExt.isEmpty ? newBase : "\(newBase).\(finalExt)"

        guard !newBase.isEmpty else {
            throw NSError(domain: "IconStore", code: 3, userInfo: [NSLocalizedDescriptionKey: "Icon name cannot be empty."])
        }

        if finalName == oldName {
            return oldName
        }

        let destURL = persistentDir.appendingPathComponent(finalName)
        if fm.fileExists(atPath: destURL.path) {
            throw NSError(domain: "IconStore", code: 4, userInfo: [NSLocalizedDescriptionKey: "An icon named “\(finalName)” already exists."])
        }

        try fm.moveItem(at: sourceURL, to: destURL)
        clearCache()
        return finalName
    }

    static func revealInFinder(_ fileName: String) {
        let target = persistentDir.appendingPathComponent(fileName)
        NSWorkspace.shared.activateFileViewerSelecting([target])
    }
}
