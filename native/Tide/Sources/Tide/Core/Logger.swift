import Foundation

enum Logger {
    private static let maxBytes: UInt64 = 2 * 1024 * 1024
    private static let queue = DispatchQueue(label: "com.jeffli.tide.logger")
    private static let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static var logsDir: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Tide", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private static func write(level: String, message: String) {
        let line = "\(formatter.string(from: Date())) \(message)\n"
        queue.async {
            let fileURL = logsDir.appendingPathComponent("\(level).log")
            let fm = FileManager.default
            if let attrs = try? fm.attributesOfItem(atPath: fileURL.path),
               let size = attrs[.size] as? UInt64, size >= maxBytes
            {
                let backup = logsDir.appendingPathComponent("\(level).log.1")
                try? fm.removeItem(at: backup)
                try? fm.moveItem(at: fileURL, to: backup)
            }
            guard let data = line.data(using: .utf8) else { return }
            if fm.fileExists(atPath: fileURL.path),
               let handle = try? FileHandle(forWritingTo: fileURL)
            {
                defer { try? handle.close() }
                handle.seekToEndOfFile()
                handle.write(data)
            } else {
                try? data.write(to: fileURL, options: .atomic)
            }
        }
    }

    static func info(_ message: String) { write(level: "info", message: message) }
    static func warn(_ message: String) { write(level: "warn", message: message) }
    static func error(_ message: String) { write(level: "error", message: message) }
}
