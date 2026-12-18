import AppKit
import UsageCore

enum RefreshReason: String {
    case startup, scheduled, manual, flyoutOpened, credentialsChanged, resumed, networkRetry
}

/// Schedules probes and turns their results into `UsageState` (docs/02-design.md §4).
/// Lives on the main thread; the keychain read, the HTTP call and a Claude Code run (FR-17) are awaited.
@MainActor
final class UsageMonitor: NSObject {
    private static let minManualGap: TimeInterval = 10
    private static let flyoutStaleAfter: TimeInterval = 60
    private static let maxBackoff: TimeInterval = 30 * 60
    private static let credentialPollInterval: TimeInterval = 30

    private let source: UsageSource
    private let cache: UsageCache?
    private let watchCredentials: Bool
    private let now: () -> Date

    private var interval: TimeInterval
    private var timer: Timer?
    private var credentialTimer: Timer?
    private var lastCredentialStamp: Date?
    private var lastAttempt: Date?
    private var rateLimitedUntil = Date.distantPast
    private var rateLimitHits = 0
    private var networkRetryTimer: Timer?
    private var networkRetryUsed = false
    private var stopped = false

    private(set) var state: UsageState
    private(set) var isBusy = false

    var onStateChanged: ((UsageState) -> Void)?
    var onBusyChanged: ((Bool) -> Void)?

    init(source: UsageSource, interval: TimeInterval, cache: UsageCache?, watchCredentials: Bool,
         initial: UsageState? = nil, now: @escaping () -> Date = { Date() }) {
        self.source = source
        self.interval = interval
        self.cache = cache
        self.watchCredentials = watchCredentials
        self.now = now
        self.state = initial ?? .initial(account: nil)
    }

    func start() {
        // Show cached values straight away (NFR-06), then fetch.
        if state.limits.isEmpty, let cached = cache?.load() {
            state.limits = cached.limits
            state.dataFetchedAt = cached.fetchedAt
        }
        if state.account == nil { state.account = source.peekAccount() }
        onStateChanged?(state)

        scheduleTimer()
        if watchCredentials {
            lastCredentialStamp = source.credentialsModifiedAt()
            let poll = Timer(timeInterval: Self.credentialPollInterval, target: self, selector: #selector(credentialTick),
                             userInfo: nil, repeats: true)
            poll.tolerance = 5
            RunLoop.main.add(poll, forMode: .common)
            credentialTimer = poll
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)

        Task { await refresh(.startup) }
    }

    func setInterval(_ newInterval: TimeInterval) {
        interval = newInterval
        scheduleTimer()
        Log.info("Refresh interval set to \(Int(newInterval / 60)) min")
    }

    func notifyFlyoutOpened() {
        if state.checkedAt == nil || now().timeIntervalSince(state.checkedAt!) > Self.flyoutStaleAfter {
            Task { await refresh(.flyoutOpened) }
        }
    }

    func refresh(_ reason: RefreshReason) async {
        if isBusy || stopped { return }

        let started = now()
        if started < rateLimitedUntil {
            Log.info("Refresh (\(reason.rawValue)) skipped: rate limited for \(Int(rateLimitedUntil.timeIntervalSince(started)))s more")
            return
        }
        if reason == .manual, let last = lastAttempt, started.timeIntervalSince(last) < Self.minManualGap { return }

        setBusy(true)
        networkRetryTimer?.invalidate()
        networkRetryTimer = nil
        lastAttempt = started
        let result = await source.fetch(userRequested: reason == .manual)
        apply(result)
        setBusy(false)
    }

    private func apply(_ result: ProbeResult) {
        if stopped { return }
        let time = now()

        if result.status == .ok {
            rateLimitHits = 0
            rateLimitedUntil = .distantPast
            state = UsageState(status: .ok, limits: result.limits, account: result.account ?? state.account,
                               dataFetchedAt: time, checkedAt: time)
            if let raw = result.rawJSON { cache?.save(rawJSON: raw, fetchedAt: time) }
        } else {
            var retryAfter: TimeInterval?
            if result.status == .rateLimited {
                rateLimitHits += 1
                retryAfter = result.retryAfter ?? Self.backoff(hits: rateLimitHits)
                rateLimitedUntil = time.addingTimeInterval(retryAfter!)
            }
            state.status = result.status
            state.account = result.status == .notLoggedIn ? result.account : (result.account ?? state.account)
            state.checkedAt = time
            state.retryAfter = retryAfter
            state.detail = result.detail
        }

        // Remember which login this result belongs to, so the poll below only reacts to later changes.
        if watchCredentials { lastCredentialStamp = source.credentialsModifiedAt() }

        Log.info("Usage state: \(state.status.rawValue) (limits=\(state.limits.count), http=\(result.httpStatus.map(String.init) ?? "-"), detail=\(result.detail ?? "-"))")
        onStateChanged?(state)
        scheduleNetworkRetry(after: result.status)
    }

    /// FR-11: one extra fetch a minute after the first network error of a streak.
    private func scheduleNetworkRetry(after status: UsageStatus) {
        guard status == .networkError else {
            networkRetryUsed = false
            return
        }
        let nextScheduledIn = timer.map { $0.fireDate.timeIntervalSinceNow }
        guard NetworkRetry.shouldRetry(after: status, alreadyRetried: networkRetryUsed, nextScheduledIn: nextScheduledIn) else { return }
        networkRetryUsed = true
        Log.info("Network error: one retry in \(Int(NetworkRetry.delay)) s")
        let retry = Timer(timeInterval: NetworkRetry.delay, target: self, selector: #selector(networkRetryTick), userInfo: nil, repeats: false)
        RunLoop.main.add(retry, forMode: .common)
        networkRetryTimer = retry
    }

    @objc private func networkRetryTick() {
        networkRetryTimer = nil
        Task { await refresh(.networkRetry) }
    }

    /// 2, 4, 8, 16 minutes, then capped at 30.
    static func backoff(hits: Int) -> TimeInterval {
        min(pow(2, Double(min(max(hits, 1), 6))) * 60, maxBackoff)
    }

    private func setBusy(_ busy: Bool) {
        isBusy = busy
        onBusyChanged?(busy)
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let next = Timer(timeInterval: interval, target: self, selector: #selector(scheduledTick), userInfo: nil, repeats: true)
        next.tolerance = min(10, interval / 10)
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    @objc private func scheduledTick() {
        Task { await refresh(.scheduled) }
    }

    /// macOS has no file to watch for the login: poll the keychain item's modification time
    /// (attributes only, no secret) while we are waiting for Claude Code to log in or refresh.
    @objc private func credentialTick() {
        guard state.status == .notLoggedIn || state.status == .tokenExpired || state.status == .unauthorized else {
            return
        }
        let stamp = source.credentialsModifiedAt()
        guard stamp != lastCredentialStamp else { return }
        lastCredentialStamp = stamp
        Task { await refresh(.credentialsChanged) }
    }

    @objc private func didWake() {
        // Errors from background wake-ups during sleep must not use up the one retry (FR-11).
        networkRetryUsed = false
        Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            await refresh(.resumed)
        }
    }

    func stop() {
        if stopped { return }
        stopped = true
        timer?.invalidate()
        credentialTimer?.invalidate()
        networkRetryTimer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}
