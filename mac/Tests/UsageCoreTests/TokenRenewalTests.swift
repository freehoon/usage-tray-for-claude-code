import Foundation
import Testing
@testable import UsageCore

/// Same cases as the Windows TokenRenewalTests (FR-17, ADR-014).
struct TokenRenewalTests {
    /// A stored login, a clock and a fake Claude Code that tests can change while the probe runs.
    private final class World: CredentialStore, @unchecked Sendable {
        private let lock = NSLock()
        private var _now = TestData.now
        private var _login: CredentialReadResult = CredentialReadResult(status: .notFound)
        private var _runs = 0
        private var _onRun: (World) -> CliRunResult = { _ in .completed }

        private func sync<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }

        var now: Date { sync { _now } }
        var runs: Int { sync { _runs } }
        func advance(_ seconds: TimeInterval) { sync { _now += seconds } }
        func onRun(_ body: @escaping (World) -> CliRunResult) { sync { _onRun = body } }

        func login(_ token: String, expiresIn seconds: TimeInterval) {
            sync {
                _login = CredentialReadResult(status: .ok, credentials: OAuthCredentials(
                    accessToken: token, expiresAt: _now + seconds, subscriptionType: "max", rateLimitTier: nil))
            }
        }
        func logOut() { sync { _login = CredentialReadResult(status: .noOAuthEntry) } }

        func read() -> CredentialReadResult { sync { _login } }
        func modificationDate() -> Date? { nil }

        func runClaudeCode() -> CliRunResult {
            let body = sync { _runs += 1; return _onRun }
            return body(self)
        }
    }

    private let world = World()
    private let api = StubTransport(body: TestData.fixture("usage-live-2026-12-03.json"))
    private let hour: TimeInterval = 3600

    private func probe() -> UsageProbe {
        let dir = "/nonexistent-\(UUID().uuidString)"
        return UsageProbe(paths: ClaudePaths(configDir: dir, credentialsFile: dir + "/c", globalConfigFile: dir + "/g"),
                          credentials: world, api: UsageApiClient(transport: { [api] in try await api.send($0) }),
                          now: { [world] in world.now },
                          renewer: TokenRenewer(now: { [world] in world.now }) { [world] in world.runClaudeCode() })
    }

    private var sentTokens: [String?] { api.requests.map { $0.value(forHTTPHeaderField: "Authorization") } }

    @Test func expiredLoginIsRenewedAndFetchedInTheSamePass() async {
        world.login("old", expiresIn: -7 * hour)
        world.onRun { $0.login("new", expiresIn: 8 * 3600); return .completed }

        let result = await probe().run()

        #expect(result.status == .ok)
        #expect(result.limits.count == 3)
        #expect(result.detail == "renewal=Renewed")
        #expect(sentTokens == ["Bearer new"]) // the expired token is never sent
        #expect(world.runs == 1)
    }

    @Test func validLoginNeverStartsClaudeCode() async {
        world.login("valid", expiresIn: hour)
        let result = await probe().run(userRequested: true)
        #expect(result.status == .ok)
        #expect(result.detail == nil)
        #expect(world.runs == 0)
    }

    @Test func missingLoginNeverStartsClaudeCode() async {
        #expect(await probe().run().status == .notLoggedIn)
        #expect(world.runs == 0)
    }

    @Test(arguments: [
        (CliRunResult.completed, "NotRenewed"), (.notFound, "CliNotFound"),
        (.startFailed, "StartFailed"), (.stillRunning, "StillRunning"),
    ])
    func failedRenewalStaysExpiredAndDoesNotCallTheApi(run: CliRunResult, outcome: String) async {
        world.login("old", expiresIn: -7 * hour)
        world.onRun { _ in run }

        let result = await probe().run()

        #expect(result.status == .tokenExpired)
        #expect(result.detail?.hasSuffix(", renewal=\(outcome)") == true)
        #expect(api.requests.isEmpty)
    }

    @Test func loginRemovedDuringTheRunIsReportedAsNotLoggedIn() async {
        world.login("old", expiresIn: -7 * hour)
        world.onRun { $0.logOut(); return .completed }
        #expect(await probe().run().status == .notLoggedIn)
        #expect(api.requests.isEmpty)
    }

    @Test func retriesWait2_4_8_16_30Minutes() async {
        world.login("old", expiresIn: -7 * hour)
        let probe = probe()
        _ = await probe.run()

        var expectedRuns = 1
        for minutes in [2, 4, 8, 16, 30, 30] {
            world.advance(Double(minutes) * 60 - 1)
            #expect(await probe.run().detail?.hasSuffix("renewal=Waiting") == true)
            #expect(world.runs == expectedRuns)

            world.advance(1)
            _ = await probe.run()
            expectedRuns += 1
            #expect(world.runs == expectedRuns)
        }
    }

    @Test func manualRefreshSkipsTheWaitAndSuccessResetsIt() async {
        world.login("old", expiresIn: -7 * hour)
        let probe = probe()
        _ = await probe.run()
        _ = await probe.run(userRequested: true)
        #expect(world.runs == 2)

        world.onRun { $0.login("new", expiresIn: 8 * 3600); return .completed }
        #expect(await probe.run(userRequested: true).status == .ok)

        // The next expiry is handled at once, not after the earlier delay.
        world.advance(8 * hour)
        #expect(await probe.run().status == .ok)
        #expect(world.runs == 4)
    }

    // MARK: finding the command

    private func find(path: String?, existing: [String]) -> String? {
        ClaudeCodeCli.find(getEnv: { $0 == "PATH" ? path : nil }, home: "/Users/someone", isExecutable: { existing.contains($0) })
    }

    @Test func findsKnownFoldersBeforePath() {
        let native = "/Users/someone/.local/bin/claude", local = "/Users/someone/.claude/local/claude"
        let brew = "/opt/homebrew/bin/claude", usr = "/usr/local/bin/claude", other = "/opt/tools/claude"
        #expect(find(path: "/opt/tools", existing: [other, usr, brew, local, native]) == native)
        #expect(find(path: "/opt/tools", existing: [other, usr, brew, local]) == local)
        #expect(find(path: "/opt/tools", existing: [other, usr, brew]) == brew)
        #expect(find(path: "/opt/tools", existing: [other, usr]) == usr)
        #expect(find(path: "/usr/bin:/opt/tools", existing: [other]) == other)
        #expect(find(path: nil, existing: []) == nil)
    }

    @Test("the desktop app's executable is \"Claude\"; starting it would open a window")
    func neverPicksAnAppBundleOrARelativeFolder() {
        let bundle = "/Applications/Claude.app/Contents/MacOS"
        #expect(find(path: bundle, existing: [bundle + "/claude"]) == nil)
        #expect(find(path: ".:bin", existing: ["./claude", "bin/claude", "claude"]) == nil)
    }

    @Test func childEnvironmentUsesTheStoredLoginAndCanFindNode() {
        let env = ClaudeCodeCli.environment(for: "/opt/tools/claude", base: [
            "PATH": "/usr/bin:/bin", "HOME": "/Users/someone", "ANTHROPIC_API_KEY": "x", "ANTHROPIC_AUTH_TOKEN": "x",
            "ANTHROPIC_BASE_URL": "x", "CLAUDE_CODE_OAUTH_TOKEN": "x",
        ])
        #expect(env == ["PATH": "/opt/tools:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin", "HOME": "/Users/someone"])
    }

    // MARK: network retry (FR-11)

    @Test func networkErrorGetsOneExtraFetchUnlessTheRegularOneIsNear() {
        #expect(NetworkRetry.shouldRetry(after: .networkError, alreadyRetried: false, nextScheduledIn: 300))
        #expect(!NetworkRetry.shouldRetry(after: .networkError, alreadyRetried: true, nextScheduledIn: 300))
        #expect(!NetworkRetry.shouldRetry(after: .networkError, alreadyRetried: false, nextScheduledIn: 119))
        for status in [UsageStatus.ok, .rateLimited, .tokenExpired, .unauthorized, .apiError] {
            #expect(!NetworkRetry.shouldRetry(after: status, alreadyRetried: false, nextScheduledIn: 300))
        }
    }
}
