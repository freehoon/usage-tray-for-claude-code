import Foundation

struct AppSettings: Codable, Equatable {
    static let allowedIntervals = [1, 2, 5, 10, 15]

    var refreshIntervalMinutes = 5
    /// macOS only: show the 5-hour percent next to the menu bar icon.
    var showPercentInMenuBar = true
    /// macOS only: the one-time "turn on open-at-login" for an installed copy has been done (ADR-011).
    var autoStartInitialized = false

    // Same key style as the Windows settings.json.
    enum CodingKeys: String, CodingKey {
        case refreshIntervalMinutes = "RefreshIntervalMinutes"
        case showPercentInMenuBar = "ShowPercentInMenuBar"
        case autoStartInitialized = "AutoStartInitialized"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        refreshIntervalMinutes = (try? c.decode(Int.self, forKey: .refreshIntervalMinutes)) ?? 5
        showPercentInMenuBar = (try? c.decode(Bool.self, forKey: .showPercentInMenuBar)) ?? true
        autoStartInitialized = (try? c.decode(Bool.self, forKey: .autoStartInitialized)) ?? false
        normalize()
    }

    mutating func normalize() {
        if !AppSettings.allowedIntervals.contains(refreshIntervalMinutes) { refreshIntervalMinutes = 5 }
    }
}

enum SettingsStore {
    static func load() -> AppSettings {
        guard let data = FileManager.default.contents(atPath: AppPaths.settingsFile) else { return AppSettings() }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            Log.warn("Settings unreadable, using defaults: \(type(of: error))")
            return AppSettings()
        }
    }

    static func save(_ settings: AppSettings) {
        do {
            try FileManager.default.createDirectory(atPath: AppPaths.settingsDir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(settings).write(to: URL(fileURLWithPath: AppPaths.settingsFile), options: .atomic)
        } catch {
            Log.error("Saving settings failed", error)
        }
    }
}
