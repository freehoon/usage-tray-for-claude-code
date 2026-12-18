import AppKit
import Combine
import UsageCore

/// One row of the usage card.
struct LimitRow: Identifiable, Equatable {
    let id: Int
    let kind: String
    let label: String
    let percentText: String
    /// 0...100, drives the bar length.
    let barValue: Double
    let resetText: String
    let isCritical: Bool
}

/// Everything `UsageCardView` shows (shared by the main window and the flyout).
struct UsageCardModel: Equatable {
    var rows: [LimitRow] = []
    var statusMessage: String?
    var isStale = false
    /// "Updated 4:57 PM" (time of the data shown).
    var lastUpdatedText = "Not updated yet"

    static func make(state: UsageState, now: Date, timeZone: TimeZone) -> UsageCardModel {
        var model = UsageCardModel()
        model.rows = state.limits.enumerated().map { index, limit in
            LimitRow(id: index, kind: limit.kind, label: limit.label, percentText: "\(limit.percent)%",
                     barValue: min(max(limit.percentPrecise, 0), 100),
                     resetText: ResetTimeFormatter.format(limit.resetsAt, now: now, timeZone: timeZone),
                     isCritical: limit.isCritical)
        }
        model.isStale = state.isStale

        var message = StatusText.message(for: state.status, retryAfter: state.retryAfter)
        if state.status == .ok && state.limits.isEmpty { message = "표시할 사용량 한도 정보가 없습니다." }
        if state.isStale, let text = message, let fetched = state.dataFetchedAt {
            message = text + " (표시 값: \(ResetTimeFormatter.formatClock(fetched, timeZone: timeZone)) 기준)"
        }
        model.statusMessage = message.map(keepCommandsTogether)

        if let fetched = state.dataFetchedAt {
            model.lastUpdatedText = "Updated \(ResetTimeFormatter.formatClock(fetched, timeZone: timeZone))"
        }
        return model
    }
}

/// Shared by the main window, the flyout and the menu bar item.
@MainActor
final class MainViewModel: ObservableObject {
    static let usageWebPage = URL(string: "https://claude.ai/settings/usage")!

    private let autoStart: AutoStart
    private var settings: AppSettings
    private let saveSettings: (AppSettings) -> Void
    private let now: () -> Date
    private let timeZone: TimeZone

    /// Wired by the app: manual refresh and interval changes go to the monitor.
    var onRefresh: (() -> Void)?
    var onIntervalChanged: ((Int) -> Void)?

    @Published private(set) var state = UsageState.initial(account: nil)
    @Published private(set) var card = UsageCardModel()
    @Published var isRefreshing = false
    @Published private(set) var autoStartEnabled = false
    @Published private(set) var refreshIntervalMinutes: Int
    @Published private(set) var showPercentInMenuBar: Bool
    @Published private(set) var accountName = "—"
    @Published private(set) var accountEmail = "—"
    @Published private(set) var accountOrg = "—"
    @Published private(set) var accountPlan = "—"
    @Published private(set) var isLoggedIn = false
    @Published private(set) var loginStatusText = "확인 중"
    @Published private(set) var lastCheckedText = "아직 확인 전"

    init(autoStart: AutoStart, settings: AppSettings, saveSettings: @escaping (AppSettings) -> Void,
         now: @escaping () -> Date = { Date() }, timeZone: TimeZone = .current) {
        self.autoStart = autoStart
        self.settings = settings
        self.saveSettings = saveSettings
        self.now = now
        self.timeZone = timeZone
        refreshIntervalMinutes = settings.refreshIntervalMinutes
        showPercentInMenuBar = settings.showPercentInMenuBar
        autoStartEnabled = autoStart.isEnabled()
    }

    var versionText: String { "v\(AppPaths.version)" }

    func refresh() {
        if !isRefreshing { onRefresh?() }
    }

    func openWeb() {
        NSWorkspace.shared.open(Self.usageWebPage)
    }

    func setAutoStart(_ enabled: Bool) {
        guard enabled != autoStartEnabled else { return }
        do {
            try autoStart.setEnabled(enabled)
        } catch {
            Log.error("Changing auto start failed", error)
        }
        autoStartEnabled = autoStart.isEnabled()
    }

    func refreshAutoStartFromSystem() {
        let enabled = autoStart.isEnabled()
        if enabled != autoStartEnabled { autoStartEnabled = enabled }
    }

    func setRefreshInterval(_ minutes: Int) {
        guard minutes != refreshIntervalMinutes, AppSettings.allowedIntervals.contains(minutes) else { return }
        settings.refreshIntervalMinutes = minutes
        saveSettings(settings)
        refreshIntervalMinutes = minutes
        onIntervalChanged?(minutes)
    }

    func setShowPercentInMenuBar(_ show: Bool) {
        guard show != showPercentInMenuBar else { return }
        settings.showPercentInMenuBar = show
        saveSettings(settings)
        showPercentInMenuBar = show
    }

    /// Tooltip for the menu bar item.
    var tooltip: String {
        var text = "Claude Usage"
        if !state.limits.isEmpty {
            text += "\n" + state.limits.map { "\(Self.shortLabel($0)) \($0.percent)%" }.joined(separator: " · ")
        }
        if state.status != .ok && state.status != .loading {
            text += "\n" + (state.isStale ? "⚠ 오래된 데이터" : "⚠ " + state.status.rawValue)
        }
        return text
    }

    /// Session (5h) limit for the menu bar ring, or nil if unknown.
    var sessionLimit: UsageLimit? {
        state.limits.first { $0.kind == "session" } ?? state.limits.first
    }

    func apply(_ newState: UsageState) {
        card = UsageCardModel.make(state: newState, now: now(), timeZone: timeZone)

        let account = newState.account
        accountName = Self.or(account?.displayName)
        accountEmail = Self.or(account?.email)
        accountOrg = Self.or(account?.organizationName)
        accountPlan = Self.or(account?.plan)

        isLoggedIn = newState.status != .notLoggedIn && account != nil
        switch newState.status {
        case .loading: loginStatusText = "확인 중"
        case .notLoggedIn: loginStatusText = "로그인 필요"
        case .tokenExpired: loginStatusText = "토큰 만료"
        case .unauthorized: loginStatusText = "인증 거부"
        default: loginStatusText = "로그인됨"
        }

        lastCheckedText = newState.checkedAt.map { "마지막 확인 \(ResetTimeFormatter.formatClock($0, timeZone: timeZone))" } ?? "아직 확인 전"
        state = newState
    }

    /// Recompute time-relative texts ("Resets at …") without new data.
    func reapply() { apply(state) }

    private static func shortLabel(_ limit: UsageLimit) -> String {
        switch limit.kind {
        case "session": return "Session"
        case "weekly_all": return "Weekly"
        default: return limit.label.hasSuffix(" limit") ? String(limit.label.dropLast(6)) : limit.label
        }
    }

    private static func or(_ value: String?) -> String {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "—" }
        return value
    }
}

/// Keeps a slash command such as "/login" on one line: the text layout may otherwise break the
/// line right after "/" (DEF-002). A word joiner (U+2060) is invisible and forbids that break.
/// Only the on-screen text changes; the Core message stays the same as on Windows.
func keepCommandsTogether(_ text: String) -> String {
    text.replacingOccurrences(of: "/login", with: "/\u{2060}login")
}
