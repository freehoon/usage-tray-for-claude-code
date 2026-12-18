import Foundation
import Testing
@testable import UsageCore

struct CredentialAndAccountTests {
    @Test func readsOAuthEntryAndIgnoresMcpEntries() {
        let result = FileCredentialStore(path: TestData.fixturePath("credentials-valid.json")).read()

        #expect(result.status == .ok)
        #expect(result.source == "file")
        #expect(result.credentials?.accessToken == "fake-access-token-not-real")
        #expect(result.credentials?.subscriptionType == "pro")
        #expect(result.credentials?.expiresAt == Date(timeIntervalSince1970: 1796281772.770))
    }

    @Test("NFR-01: the token must never appear in any description (logs, errors, debugger)")
    func descriptionsNeverContainTheToken() {
        let result = FileCredentialStore(path: TestData.fixturePath("credentials-valid.json")).read()
        let credentials = result.credentials!

        var dumped = ""
        dump(credentials, to: &dumped)
        dump(result, to: &dumped)
        let texts = ["\(credentials)", String(describing: credentials), String(reflecting: credentials),
                     "\(result)", String(reflecting: result), dumped]
        for text in texts {
            #expect(!text.contains("fake-access-token"))
            #expect(!text.contains("fake-refresh-token"))
        }
        #expect("\(credentials)".contains("<redacted>"))
    }

    @Test("FR-09 / FR-12: missing store and missing entry are reported separately")
    func missingFileAndMissingEntry() {
        let missing = (NSTemporaryDirectory() as NSString).appendingPathComponent(UUID().uuidString + ".json")
        #expect(FileCredentialStore(path: missing).read().status == .notFound)
        #expect(FileCredentialStore(path: TestData.fixturePath("credentials-no-oauth.json")).read().status == .noOAuthEntry)
    }

    @Test func malformedJsonDoesNotLeakContentInError() {
        let result = CredentialParser.parse(Data(#"{ "claudeAiOauth": { "accessToken": "secret-value" "#.utf8))
        #expect(result.status == .unreadable)
        #expect(!(result.error ?? "").contains("secret-value"))
    }

    @Test func expiryUsesASafetyMargin() {
        let now = Date()
        #expect(OAuthCredentials(accessToken: "t", expiresAt: now.addingTimeInterval(10), subscriptionType: nil, rateLimitTier: nil).isExpired(now: now))
        #expect(!OAuthCredentials(accessToken: "t", expiresAt: now.addingTimeInterval(600), subscriptionType: nil, rateLimitTier: nil).isExpired(now: now))
        #expect(!OAuthCredentials(accessToken: "t", expiresAt: nil, subscriptionType: nil, rateLimitTier: nil).isExpired(now: now))
    }

    @Test("ADR-010: keychain first, then the plain file; a store that has an entry wins")
    func chainedStoreOrder() {
        struct Fixed: CredentialStore {
            let result: CredentialReadResult
            func read() -> CredentialReadResult { result }
            func modificationDate() -> Date? { nil }
        }
        let file = FileCredentialStore(path: TestData.fixturePath("credentials-valid.json"))

        let fallsBack = ChainedCredentialStore([Fixed(result: .init(status: .notFound, source: "keychain")), file]).read()
        #expect(fallsBack.status == .ok)
        #expect(fallsBack.source == "file")

        let keychainWins = ChainedCredentialStore([Fixed(result: .init(status: .unreadable, error: "x", source: "keychain")), file]).read()
        #expect(keychainWins.status == .unreadable)

        #expect(ChainedCredentialStore([Fixed(result: .init(status: .notFound))]).read().status == .notFound)
    }

    @Test("a keychain item that does not exist is NotFound, not an error")
    func missingKeychainItem() {
        let store = KeychainCredentialStore(service: "ClaudeUsageTray-test-missing-" + UUID().uuidString)
        #expect(store.read().status == .notFound)
        #expect(store.modificationDate() == nil)
        #expect(!store.itemExists())
    }

    @Test(".claude.json may contain duplicate keys; we only need oauthAccount")
    func readsAccountFromGlobalConfig() {
        let account = AccountReader.read(TestData.fixturePath("claude-global.json"))

        #expect(account?.displayName == "Sample User")
        #expect(account?.email == "user@example.com")
        #expect(account?.organizationName == "Example Org")
    }

    @Test func accountIsNilWhenMissing() {
        #expect(AccountReader.parse(Data(#"{"numStartups":1}"#.utf8)) == nil)
        #expect(AccountReader.read((NSTemporaryDirectory() as NSString).appendingPathComponent(UUID().uuidString + ".json")) == nil)
    }

    @Test(arguments: [
        ("pro", nil, "Pro"),
        ("max", "default_claude_max_20x", "Max 20x"),
        ("max", "default_claude_max_5x", "Max 5x"),
        ("team", nil, "Team"),
        ("custom", nil, "Custom"),
        (nil, nil, nil),
    ] as [(String?, String?, String?)])
    func planNames(subscription: String?, tier: String?, expected: String?) {
        #expect(PlanFormatter.format(subscriptionType: subscription, rateLimitTier: tier) == expected)
    }

    @Test(arguments: [("someone@gmail.com", "s***@gmail.com"), ("x@y.z", "x***@y.z"), ("nope", "***")])
    func emailMasking(email: String, expected: String) {
        #expect(AccountInfo.maskEmail(email) == expected)
    }

    @Test("reports must not carry full e-mails, even inside organisation names", arguments: [
        ("someone@gmail.com's Organization", "s***@gmail.com's Organization"),
        ("Example Org", "Example Org"),
        ("a@b.co and c@d.io", "a***@b.co and c***@d.io"),
    ])
    func emailsInsideTextAreMasked(text: String, expected: String) {
        #expect(AccountInfo.maskEmailsIn(text) == expected)
    }
}
