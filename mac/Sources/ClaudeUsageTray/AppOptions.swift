import Foundation
import UsageCore

enum AppMode {
    case normal
    case selfTest
    case snapshot
    case uninstallCleanup
}

/// Command line options. See docs/02-design.md §8 and §10.
struct AppOptions {
    var mode: AppMode = .normal
    var background = false
    var showFlyout = false
    var showMenu = false
    var fixturePath: String?
    var simulate: UsageStatus?
    var outPath: String?
    var snapshotPath: String?
    var snapshotTarget = "card"
    var now: Date?
    var timeZone: TimeZone?
    var scale: Double = 1.0
    var errors: [String] = []

    var isFixtureMode: Bool { fixturePath != nil || simulate != nil }

    static func parse(_ args: [String]) -> AppOptions {
        var o = AppOptions()
        var i = 0
        func next(_ flag: String) -> String? {
            if i + 1 < args.count {
                i += 1
                return args[i]
            }
            o.errors.append("\(flag) requires a value")
            return nil
        }

        while i < args.count {
            let arg = args[i]
            switch arg.lowercased() {
            case "--background":
                o.background = true
            case "--show-flyout":
                o.showFlyout = true
            case "--show-menu":
                o.showMenu = true
            case "--fixture":
                o.fixturePath = full(next(arg))
            case "--simulate":
                let name = next(arg)
                if let name, let status = UsageStatus(name: name) { o.simulate = status }
                else { o.errors.append("Unknown --simulate status: \(name ?? "")") }
            case "--selftest":
                o.mode = .selfTest
            case "--out":
                o.outPath = full(next(arg))
            case "--snapshot":
                o.mode = .snapshot
                o.snapshotPath = full(next(arg))
            case "--target":
                o.snapshotTarget = (next(arg) ?? "card").lowercased()
            case "--now":
                let text = next(arg)
                if let text, let date = parseDate(text) { o.now = date }
                else { o.errors.append("Invalid --now: \(text ?? "")") }
            case "--tz":
                let id = next(arg)
                if let id, let zone = TimeZone(identifier: id) { o.timeZone = zone }
                else { o.errors.append("Unknown time zone: \(id ?? "")") }
            case "--scale":
                let text = next(arg)
                if let text, let scale = Double(text), scale > 0, scale <= 4 { o.scale = scale }
                else { o.errors.append("Invalid --scale: \(text ?? "")") }
            case "--uninstall-cleanup":
                o.mode = .uninstallCleanup
            default:
                o.errors.append("Unknown argument: \(arg)")
            }
            i += 1
        }
        return o
    }

    private static func full(_ path: String?) -> String? {
        guard let path else { return nil }
        let expanded = (path as NSString).expandingTildeInPath
        if expanded.hasPrefix("/") { return (expanded as NSString).standardizingPath }
        let cwd = FileManager.default.currentDirectoryPath
        return ((cwd as NSString).appendingPathComponent(expanded) as NSString).standardizingPath
    }

    private static func parseDate(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: text)
    }
}
