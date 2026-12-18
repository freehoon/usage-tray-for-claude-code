import Foundation

/// Minimal file logger. NFR-01: never pass tokens, keychain or file contents to it — only
/// statuses, HTTP codes and error type names.
enum Log {
    private static let maxBytes: UInt64 = 1024 * 1024
    private static let lock = NSLock()
    private static var file: String?

    static func initialize() {
        do {
            try FileManager.default.createDirectory(atPath: AppPaths.logDir, withIntermediateDirectories: true)
            file = AppPaths.logFile
        } catch {
            file = nil
        }
    }

    static func info(_ message: String) { write("INFO", message) }
    static func warn(_ message: String) { write("WARN", message) }

    /// Logs the error's type and code only; messages may quote data we must not keep.
    static func error(_ message: String, _ error: Error? = nil) {
        guard let error else { return write("ERROR", message) }
        let ns = error as NSError
        write("ERROR", "\(message) | \(type(of: error)) \(ns.domain) \(ns.code)")
    }

    private static func write(_ level: String, _ message: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let file else { return }

        let manager = FileManager.default
        if let size = (try? manager.attributesOfItem(atPath: file))?[.size] as? UInt64, size > maxBytes {
            let old = (AppPaths.logDir as NSString).appendingPathComponent("app.1.log")
            try? manager.removeItem(atPath: old)
            try? manager.moveItem(atPath: file, toPath: old)
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS xxx"
        let line = Data("\(formatter.string(from: Date())) [\(level)] \(message)\n".utf8)

        if let handle = FileHandle(forWritingAtPath: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        } else {
            manager.createFile(atPath: file, contents: line)
        }
    }
}
