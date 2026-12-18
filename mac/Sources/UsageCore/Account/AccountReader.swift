import Foundation

/// Reads `oauthAccount` from Claude Code's global config (`~/.claude.json`).
public enum AccountReader {
    /// - Returns: nil when the file is missing, unreadable or has no oauthAccount.
    public static func read(_ globalConfigPath: String) -> AccountInfo? {
        guard FileManager.default.fileExists(atPath: globalConfigPath),
              let data = SharedFile.read(globalConfigPath) else { return nil }
        return parse(data)
    }

    public static func parse(_ data: Data) -> AccountInfo? {
        guard let root = (try? Json.parse(data)) as? JsonObject,
              let account = root.obj("oauthAccount") else { return nil }

        var name = account.str("displayName")
        if isBlank(name) { name = account.str("fullName") }

        return AccountInfo(
            displayName: isBlank(name) ? nil : name,
            email: account.str("emailAddress"),
            organizationName: account.str("organizationName"),
            plan: nil)
    }

    private static func isBlank(_ text: String?) -> Bool {
        text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
    }
}
