import Foundation
import UsageCore

/// --selftest (ADR-006): one real probe without UI, written as JSON for the verifier.
/// The report never contains the token; the e-mail is masked.
enum SelfTest {
    static func run(_ options: AppOptions) async -> Int32 {
        let outPath = options.outPath ?? (AppPaths.cacheDir as NSString).appendingPathComponent("selftest.json")

        let paths = ClaudePaths.resolve()
        let store = ChainedCredentialStore.standard(paths: paths)
        let keychain = KeychainCredentialStore(service: paths.keychainService)
        let probe = UsageProbe(paths: paths, credentials: store, api: UsageApiClient(userAgent: AppPaths.userAgent))
        let result = await probe.run()

        let now = Date()
        let timeZone = options.timeZone ?? .current
        let exitCode = exitCode(for: result.status)
        let credentials = result.credentials?.credentials
        let autoStart = SystemAutoStart.make()
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let report: [String: Any] = [
            "ok": result.status == .ok,
            "exitCode": Int(exitCode),
            "status": result.status.rawValue,
            "detail": orNull(result.detail),
            "version": AppPaths.version,
            "platform": platform(),
            "checkedAt": iso.string(from: now),
            "timeZone": timeZone.identifier,
            "paths": [
                "configDir": paths.configDir,
                "keychainService": paths.keychainService,
                "keychainItemExists": keychain.itemExists(),
                "credentialsFile": paths.credentialsFile,
                "credentialsFileExists": FileManager.default.fileExists(atPath: paths.credentialsFile),
                "globalConfigFile": paths.globalConfigFile,
                "globalConfigExists": FileManager.default.fileExists(atPath: paths.globalConfigFile),
            ] as [String: Any],
            "credentials": [
                "status": orNull(result.credentials?.status.rawValue),
                "source": orNull(result.credentials?.source),
                "tokenPresent": credentials != nil,
                "expiresAt": orNull(credentials?.expiresAt.map { iso.string(from: $0) }),
                "expired": orNull(credentials?.isExpired(now: now)),
                "subscriptionType": orNull(credentials?.subscriptionType),
                "rateLimitTier": orNull(credentials?.rateLimitTier),
            ] as [String: Any],
            "account": result.account.map { account -> Any in
                [
                    "displayName": orNull(account.displayName),
                    "emailMasked": orNull(AccountInfo.maskEmail(account.email)),
                    "organizationName": orNull(AccountInfo.maskEmailsIn(account.organizationName)),
                    "plan": orNull(account.plan),
                ] as [String: Any]
            } ?? NSNull(),
            "api": [
                "endpoint": UsageApiClient.defaultEndpoint,
                "httpStatus": orNull(result.httpStatus),
                "durationMs": orNull(result.duration.map { Int($0 * 1000) }),
                "retryAfterSeconds": orNull(result.retryAfter.map { Int($0) }),
            ] as [String: Any],
            "limits": result.limits.map { limit -> [String: Any] in
                [
                    "kind": limit.kind,
                    "label": limit.label,
                    "percent": limit.percent,
                    "percentPrecise": NSDecimalNumber(string: "\(limit.percentPrecise)"), // prints 7.1, not 7.0999999999999996
                    "severity": limit.severity,
                    "resetsAt": orNull(limit.resetsAt.map { iso.string(from: $0) }),
                    "resetText": ResetTimeFormatter.format(limit.resetsAt, now: now, timeZone: timeZone),
                ]
            },
            "autoStart": [
                "enabled": autoStart.isEnabled(),
                "status": autoStart.statusText,
            ] as [String: Any],
        ]

        write(outPath, report)
        Log.info("Self-test finished: \(result.status.rawValue) (exit \(exitCode))")
        print("selftest: \(result.status.rawValue) (exit \(exitCode)) -> \(outPath)")
        return exitCode
    }

    static func exitCode(for status: UsageStatus) -> Int32 {
        switch status {
        case .ok: return 0
        case .notLoggedIn: return 2
        case .tokenExpired: return 3
        case .unauthorized, .forbidden: return 4
        case .rateLimited: return 5
        case .networkError: return 6
        case .apiError: return 7
        case .parseError: return 8
        case .loading: return 9
        }
    }

    private static func orNull(_ value: Any?) -> Any { value ?? NSNull() }

    private static func platform() -> String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(arm64)
        let arch = "arm64"
        #else
        let arch = "x86_64"
        #endif
        return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion) (\(arch))"
    }

    private static func write(_ path: String, _ report: [String: Any]) {
        do {
            try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            try data.write(to: URL(fileURLWithPath: path), options: .atomic)
        } catch {
            Log.error("Writing the self-test report failed", error)
        }
    }
}
