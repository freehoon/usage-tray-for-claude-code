import Foundation

/// One read-only pass: read credentials → (expired: have Claude Code renew them) → read account → call API → parse.
/// Never refreshes the token itself and never writes to Claude Code's keychain item or files (ADR-002, ADR-014).
public final class UsageProbe: Sendable {
    public let paths: ClaudePaths
    private let credentials: any CredentialStore
    private let api: UsageApiClient
    private let now: @Sendable () -> Date
    private let renewer: TokenRenewer?

    /// - Parameter renewer: nil: an expired login is only reported (--selftest).
    public init(paths: ClaudePaths, credentials: any CredentialStore, api: UsageApiClient,
                now: @escaping @Sendable () -> Date = { Date() }, renewer: TokenRenewer? = nil) {
        self.paths = paths
        self.credentials = credentials
        self.api = api
        self.now = now
        self.renewer = renewer
    }

    /// - Parameter userRequested: the user pressed refresh, so a renewal doesn't wait out its retry delay.
    public func run(userRequested: Bool = false) async -> ProbeResult {
        let started = Date()
        let store = credentials
        // The keychain read runs a short-lived helper process; keep it off the caller's thread.
        let readLogin: @Sendable () async -> CredentialReadResult = {
            await Task.detached(priority: .userInitiated) { store.read() }.value
        }
        var read = await readLogin()
        var renewal: String?
        if let renewer, let stored = read.credentials, stored.isExpired(now: now()) {
            let (outcome, login) = await renewer.renew(userRequested: userRequested, reread: readLogin)
            renewal = "renewal=\(outcome.rawValue)"
            if let login { read = login }
        }
        let account = self.account(with: read)

        guard read.status == .ok, let oauth = read.credentials else {
            return ProbeResult(status: .notLoggedIn, account: account,
                               detail: read.status.rawValue + (read.error.map { ": \($0)" } ?? ""),
                               credentials: read, duration: Date().timeIntervalSince(started))
        }

        if oauth.isExpired(now: now()) {
            let expiry = oauth.expiresAt.map { ISO8601DateFormatter().string(from: $0) } ?? "-"
            return ProbeResult(status: .tokenExpired, account: account, detail: "expiresAt=\(expiry)" + (renewal.map { ", \($0)" } ?? ""),
                               credentials: read, duration: Date().timeIntervalSince(started))
        }

        let fetch = await api.fetch(accessToken: oauth.accessToken)
        let status: UsageStatus
        switch fetch.status {
        case .ok: status = .ok
        case .unauthorized: status = .unauthorized
        case .forbidden: status = .forbidden
        case .rateLimited: status = .rateLimited
        case .networkError, .timeout: status = .networkError
        case .parseError: status = .parseError
        case .httpError: status = .apiError
        }

        return ProbeResult(status: status, limits: fetch.limits, account: account, rawJSON: fetch.rawJSON,
                           retryAfter: fetch.retryAfter, detail: fetch.error ?? renewal, httpStatus: fetch.httpStatus,
                           credentials: read, duration: Date().timeIntervalSince(started))
    }

    private func account(with read: CredentialReadResult) -> AccountInfo? {
        let plan = PlanFormatter.format(subscriptionType: read.credentials?.subscriptionType,
                                        rateLimitTier: read.credentials?.rateLimitTier)
        guard let account = AccountReader.read(paths.globalConfigFile) else {
            return plan == nil ? nil : AccountInfo(displayName: nil, email: nil, organizationName: nil, plan: plan)
        }
        return account.withPlan(plan)
    }

    /// Account from `~/.claude.json` only: no keychain access and no network, for the first paint.
    /// The plan is filled in by the first `run()`.
    public func readAccountOnly() -> AccountInfo? {
        AccountReader.read(paths.globalConfigFile)
    }
}
