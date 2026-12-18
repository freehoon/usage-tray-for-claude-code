import Foundation

/// Tells whether the app was started right after the user logged in (ADR-011).
/// macOS does not always mark a login item launch with `keyAELaunchedAsLogInItem`
/// (seen with `SMAppService.mainApp` and with apps reopened at login), so the app also
/// compares its start time with the console session's login time.
public enum LoginSession {
    /// Starts later than this after login count as a normal (manual) start.
    public static let window: TimeInterval = 120

    public static func isSoonAfterLogin(start: Date, loginAt: Date?, window: TimeInterval = LoginSession.window) -> Bool {
        guard let loginAt else { return false }
        let elapsed = start.timeIntervalSince(loginAt)
        // utmpx keeps whole seconds; allow a little slack before the recorded second.
        return elapsed >= -2 && elapsed <= window
    }

    /// Login time of the current user's console (GUI) session from utmpx, latest entry wins.
    public static func consoleLoginTime(user: String = NSUserName()) -> Date? {
        setutxent()
        defer { endutxent() }
        var latest: Date?
        while let entry = getutxent() {
            let record = entry.pointee
            guard record.ut_type == USER_PROCESS else { continue }
            let line = withUnsafeBytes(of: record.ut_line) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            let name = withUnsafeBytes(of: record.ut_user) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            guard line == "console", name == user else { continue }
            let time = Date(timeIntervalSince1970: TimeInterval(record.ut_tv.tv_sec) + TimeInterval(record.ut_tv.tv_usec) / 1_000_000)
            if latest == nil || time > latest! { latest = time }
        }
        return latest
    }
}
