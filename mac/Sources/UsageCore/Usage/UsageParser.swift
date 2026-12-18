import Foundation

public enum UsageFormatError: Error, Equatable {
    /// The body is not JSON at all (e.g. an HTML error page).
    case notJSON
    /// The body is JSON but not an object.
    case notAnObject
}

/// Parses the `/api/oauth/usage` response. The endpoint is undocumented, so the parser is
/// deliberately tolerant: missing fields are skipped, unknown kinds are still shown (NFR-03).
public enum UsageParser {
    private static let legacyKeys: [(key: String, kind: String, label: String)] = [
        ("five_hour", "session", "Session (5hr)"),
        ("seven_day", "weekly_all", "Weekly (7 day)"),
        ("seven_day_opus", "weekly_scoped", "Opus limit"),
        ("seven_day_sonnet", "weekly_scoped", "Sonnet limit"),
    ]

    public static func parse(_ data: Data) throws -> [UsageLimit] {
        let parsed: Any
        do {
            parsed = try Json.parse(data)
        } catch {
            throw UsageFormatError.notJSON
        }
        guard let root = parsed as? JsonObject else { throw UsageFormatError.notAnObject }

        if let limits = root["limits"] as? [Any], !limits.isEmpty {
            let result = parseLimitsArray(limits)
            if !result.isEmpty { return result }
        }
        return parseLegacy(root)
    }

    public static func parse(_ json: String) throws -> [UsageLimit] {
        try parse(Data(json.utf8))
    }

    private static func parseLimitsArray(_ array: [Any]) -> [UsageLimit] {
        var result: [UsageLimit] = []
        for entry in array {
            guard let item = entry as? JsonObject else { continue }

            let percent = item.num("percent")
            guard let precise = item.num("percent_precise") ?? percent else { continue }

            let kind = item.str("kind") ?? "unknown"
            result.append(UsageLimit(
                kind: kind,
                label: label(for: kind, item: item),
                percent: roundPercent(percent ?? precise),
                percentPrecise: precise,
                resetsAt: item.date("resets_at"),
                severity: (item.str("severity") ?? "normal").lowercased()))
        }
        return result
    }

    private static func parseLegacy(_ root: JsonObject) -> [UsageLimit] {
        var result: [UsageLimit] = []
        for (key, kind, label) in legacyKeys {
            guard let window = root.obj(key), let utilization = window.num("utilization") else { continue }
            result.append(UsageLimit(
                kind: kind,
                label: label,
                percent: roundPercent(utilization),
                percentPrecise: window.num("utilization_precise") ?? utilization,
                resetsAt: window.date("resets_at"),
                severity: "normal"))
        }
        return result
    }

    /// Half away from zero, so 14.5 shows as 15% like the Claude app.
    private static func roundPercent(_ value: Double) -> Int {
        Int(max(-1_000_000, min(1_000_000, value)).rounded(.toNearestOrAwayFromZero))
    }

    static func label(for kind: String, item: JsonObject) -> String {
        switch kind {
        case "session": return "Session (5hr)"
        case "weekly_all": return "Weekly (7 day)"
        default: return scopedLabel(item) ?? prettify(kind)
        }
    }

    private static func scopedLabel(_ item: JsonObject) -> String? {
        guard let scope = item.obj("scope") else { return nil }

        var name: String?
        if let model = scope.obj("model") { name = model.str("display_name") ?? model.str("id") }
        if isBlank(name) { name = nameOf(scope, "surface") }
        guard let name, !isBlank(name) else { return nil }
        return "\(name) limit"
    }

    private static func nameOf(_ scope: JsonObject, _ property: String) -> String? {
        if let text = scope.str(property) { return text }
        if let object = scope.obj(property) { return object.str("display_name") ?? object.str("name") }
        return nil
    }

    /// "weekly_scoped" → "Weekly scoped".
    static func prettify(_ kind: String) -> String {
        let text = kind.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "Limit" }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func isBlank(_ text: String?) -> Bool {
        text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
    }
}
