import Foundation

/// Where this app keeps its own files (docs/02-design.md §10.3).
enum AppPaths {
    static let appName = "ClaudeUsageTray"
    static let bundleIdentifier = "com.freehoon.ClaudeUsageTray"
    static let dataDirEnvVar = "CLAUDE_USAGE_TRAY_DATA_DIR"

    /// Verification runs put settings, cache and logs in one throw-away folder.
    private static var overrideDir: String? {
        guard let dir = ProcessInfo.processInfo.environment[dataDirEnvVar], !dir.isEmpty else { return nil }
        return ((dir as NSString).expandingTildeInPath as NSString).standardizingPath
    }

    private static func library(_ sub: String) -> String {
        (NSHomeDirectory() as NSString).appendingPathComponent("Library/\(sub)/\(appName)")
    }

    static var settingsDir: String { overrideDir ?? library("Application Support") }
    static var cacheDir: String { overrideDir ?? library("Caches") }
    static var logDir: String { overrideDir.map { ($0 as NSString).appendingPathComponent("logs") } ?? library("Logs") }

    static var settingsFile: String { (settingsDir as NSString).appendingPathComponent("settings.json") }
    static var cacheFile: String { (cacheDir as NSString).appendingPathComponent("last-usage.json") }
    static var logFile: String { (logDir as NSString).appendingPathComponent("app.log") }

    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"
    }

    static var userAgent: String { "ClaudeUsageTray/\(version) (macOS)" }

    /// True when running from an installed copy (/Applications or ~/Applications), not a dev build.
    static var isInstalledCopy: Bool {
        let path = Bundle.main.bundlePath
        return path.hasPrefix("/Applications/") || path.hasPrefix((NSHomeDirectory() as NSString).appendingPathComponent("Applications") + "/")
    }
}
