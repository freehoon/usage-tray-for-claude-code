import Foundation
import Testing
@testable import UsageCore

struct ApiAndProbeTests {
    private func client(_ stub: StubTransport) -> UsageApiClient {
        UsageApiClient(transport: { try await stub.send($0) })
    }

    @Test("design §3.1: required headers")
    func sendsBearerTokenAndBetaHeader() async {
        let stub = StubTransport(body: TestData.fixture("usage-live-2026-12-03.json"))

        let result = await client(stub).fetch(accessToken: "fake-token")

        #expect(result.status == .ok)
        #expect(result.limits.count == 3)
        let request = stub.requests[0]
        #expect(request.url?.absoluteString == UsageApiClient.defaultEndpoint)
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer fake-token")
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == UsageApiClient.betaHeaderValue)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test("FR-12", arguments: [
        (401, FetchStatus.unauthorized), (403, .forbidden), (500, .httpError), (502, .httpError),
    ])
    func mapsHttpErrors(code: Int, expected: FetchStatus) async {
        #expect(await client(StubTransport(status: code)).fetch(accessToken: "t").status == expected)
    }

    @Test("NFR-02")
    func rateLimitReadsRetryAfter() async {
        let result = await client(StubTransport(status: 429, headers: ["Retry-After": "90"])).fetch(accessToken: "t")

        #expect(result.status == .rateLimited)
        #expect(result.retryAfter == 90)
    }

    @Test func rateLimitWithoutRetryAfter() async {
        let result = await client(StubTransport(status: 429)).fetch(accessToken: "t")
        #expect(result.status == .rateLimited)
        #expect(result.retryAfter == nil)
    }

    @Test func htmlBodyIsAParseErrorNotACrash() async {
        let stub = StubTransport(body: Data("<html>maintenance</html>".utf8))
        #expect(await client(stub).fetch(accessToken: "t").status == .parseError)
    }

    @Test func networkFailureAndTimeoutAreReported() async {
        #expect(await client(StubTransport(error: URLError(.cannotFindHost))).fetch(accessToken: "t").status == .networkError)
        #expect(await client(StubTransport(error: URLError(.timedOut))).fetch(accessToken: "t").status == .timeout)
    }

    @Test("NFR-01: error text never carries the token")
    func errorsDoNotCarryTheToken() async {
        let result = await client(StubTransport(error: URLError(.notConnectedToInternet))).fetch(accessToken: "secret-token-value")
        #expect(!(result.error ?? "").contains("secret-token-value"))
    }

    @Test("ADR-002: no credentials → no network call at all")
    func probeWithoutCredentialsDoesNotCallTheApi() async {
        let stub = StubTransport()
        let dir = (NSTemporaryDirectory() as NSString).appendingPathComponent("cut-" + UUID().uuidString)
        let paths = ClaudePaths(configDir: dir, credentialsFile: dir + "/.credentials.json", globalConfigFile: dir + "/.claude.json")

        let result = await UsageProbe(paths: paths, credentials: FileCredentialStore(path: paths.credentialsFile), api: client(stub)).run()

        #expect(result.status == .notLoggedIn)
        #expect(stub.requests.isEmpty)
    }

    @Test("ADR-002: expired token → no network call, TokenExpired")
    func probeWithExpiredTokenDoesNotCallTheApi() async throws {
        let stub = StubTransport()
        let dir = TestData.temporaryDirectory()
        defer { try? FileManager.default.removeItem(atPath: dir) }

        let expired = Int64((Date().timeIntervalSince1970 - 3600) * 1000)
        let json = #"{"claudeAiOauth":{"accessToken":"fake","expiresAt":\#(expired),"subscriptionType":"max","rateLimitTier":"default_claude_max_20x"}}"#
        try Data(json.utf8).write(to: URL(fileURLWithPath: dir + "/.credentials.json"))
        try FileManager.default.copyItem(atPath: TestData.fixturePath("claude-global.json"), toPath: dir + "/.claude.json")
        let paths = ClaudePaths.resolve(getEnv: { $0 == ClaudePaths.configDirEnvVar ? dir : nil })

        let result = await UsageProbe(paths: paths, credentials: FileCredentialStore(path: paths.credentialsFile), api: client(stub)).run()

        #expect(result.status == .tokenExpired)
        #expect(stub.requests.isEmpty)
        #expect(result.account?.plan == "Max 20x")
        #expect(result.account?.displayName == "Sample User")
    }

    @Test func probeWithValidTokenFetchesUsage() async throws {
        let stub = StubTransport(body: TestData.fixture("usage-live-2026-12-03.json"))
        let dir = TestData.temporaryDirectory()
        defer { try? FileManager.default.removeItem(atPath: dir) }
        try FileManager.default.copyItem(atPath: TestData.fixturePath("credentials-valid.json"), toPath: dir + "/.credentials.json")
        let paths = ClaudePaths.resolve(getEnv: { $0 == ClaudePaths.configDirEnvVar ? dir : nil })
        let beforeExpiry = Date(timeIntervalSince1970: 1796281772.770 - 3600)

        let result = await UsageProbe(paths: paths, credentials: FileCredentialStore(path: paths.credentialsFile),
                                      api: client(stub), now: { beforeExpiry }).run()

        #expect(result.status == .ok)
        #expect(result.limits.count == 3)
        #expect(result.account?.plan == "Pro")
        #expect(stub.requests.count == 1)
    }

    @Test func pathsDefaultAndOverride() {
        let defaults = ClaudePaths.resolve(getEnv: { _ in nil }, home: "/Users/someone")
        #expect(defaults.credentialsFile == "/Users/someone/.claude/.credentials.json")
        #expect(defaults.globalConfigFile == "/Users/someone/.claude.json")
        #expect(defaults.keychainService == "Claude Code-credentials")

        let custom = ClaudePaths.resolve(getEnv: { _ in "/opt/cc" }, home: "/Users/someone")
        #expect(custom.credentialsFile == "/opt/cc/.credentials.json")
        #expect(custom.globalConfigFile == "/opt/cc/.claude.json")
        #expect(custom.keychainService.hasPrefix("Claude Code-credentials-"))
        #expect(custom.keychainService.count == "Claude Code-credentials-".count + 8)
    }

    @Test(arguments: [UsageStatus.tokenExpired, .notLoggedIn, .parseError, .rateLimited, .networkError])
    func everyErrorStatusHasAMessage(status: UsageStatus) {
        #expect(!(StatusText.message(for: status) ?? "").isEmpty)
    }

    @Test func waitTextAndSimulateNames() {
        #expect(StatusText.message(for: .rateLimited, retryAfter: 120) == "요청이 많아 2분 후 다시 시도합니다.")
        #expect(StatusText.formatWait(45) == "45초")
        #expect(UsageStatus(name: "tokenexpired") == .tokenExpired)
        #expect(UsageStatus(name: "nope") == nil)
    }

    @Test func staleFlagOnlyWhenOldValuesAreShownAfterAFailure() {
        let limit = UsageLimit(kind: "session", label: "Session (5hr)", percent: 10, percentPrecise: 10, resetsAt: nil, severity: "normal")
        #expect(!UsageState(status: .ok, limits: [limit], account: nil, dataFetchedAt: nil, checkedAt: nil).isStale)
        #expect(UsageState(status: .networkError, limits: [limit], account: nil, dataFetchedAt: nil, checkedAt: nil).isStale)
        #expect(!UsageState(status: .networkError, limits: [], account: nil, dataFetchedAt: nil, checkedAt: nil).isStale)
    }
}
