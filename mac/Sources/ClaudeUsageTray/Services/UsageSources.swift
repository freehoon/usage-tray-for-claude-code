import Foundation
import UsageCore

protocol UsageSource {
    /// Account info without keychain access or a network call (for the first paint).
    func peekAccount() -> AccountInfo?
    /// - Parameter userRequested: the user pressed refresh (FR-17: renew an expired login without waiting).
    func fetch(userRequested: Bool) async -> ProbeResult
    /// When the stored login last changed (no secret is read). nil if unknown.
    func credentialsModifiedAt() -> Date?
}

/// Real data: Claude Code's keychain login + usage API.
struct LiveUsageSource: UsageSource {
    private let probe: UsageProbe
    private let store: ChainedCredentialStore

    init(paths: ClaudePaths) {
        store = ChainedCredentialStore.standard(paths: paths)
        let runner = ClaudeCodeRunner(workingDirectory: AppPaths.cacheDir, log: { Log.info($0) })
        probe = UsageProbe(paths: paths, credentials: store, api: UsageApiClient(userAgent: AppPaths.userAgent),
                           renewer: TokenRenewer { await runner.run() })
    }

    func peekAccount() -> AccountInfo? { probe.readAccountOnly() }
    func fetch(userRequested: Bool) async -> ProbeResult { await probe.run(userRequested: userRequested) }
    func credentialsModifiedAt() -> Date? { store.modificationDate() }
}

/// --fixture / --simulate (ADR-006): no keychain, no network. The first fetch returns the
/// simulated status (if any); later fetches return the fixture data as Ok.
final class FixtureUsageSource: UsageSource {
    private let fixturePath: String?
    private var simulate: UsageStatus?

    init(fixturePath: String?, simulate: UsageStatus?) {
        self.fixturePath = fixturePath
        self.simulate = simulate
    }

    func peekAccount() -> AccountInfo? { simulate == .notLoggedIn ? nil : SampleData.account }

    func loadLimits() -> [UsageLimit] {
        guard let fixturePath, let data = FileManager.default.contents(atPath: fixturePath) else { return [] }
        return (try? UsageParser.parse(data)) ?? []
    }

    func fetch(userRequested: Bool) async -> ProbeResult {
        try? await Task.sleep(nanoseconds: 250_000_000)

        let simulated = simulate
        simulate = nil
        if let simulated, simulated != .ok {
            return ProbeResult(status: simulated, account: simulated == .notLoggedIn ? nil : SampleData.account,
                               retryAfter: simulated == .rateLimited ? 120 : nil, detail: "simulated")
        }

        guard let fixturePath, let data = FileManager.default.contents(atPath: fixturePath) else {
            return ProbeResult(status: .ok, account: SampleData.account)
        }
        do {
            return ProbeResult(status: .ok, limits: try UsageParser.parse(data), account: SampleData.account, rawJSON: data)
        } catch {
            return ProbeResult(status: .parseError, account: SampleData.account, detail: String(describing: error))
        }
    }

    func credentialsModifiedAt() -> Date? { nil }
}

enum SampleData {
    /// Obviously fake account for fixtures and snapshots.
    static let account = AccountInfo(displayName: "Sample User", email: "user@example.com", organizationName: "Example Org", plan: "Pro")
}
