import Foundation

/// What happened to the Claude Code process.
public enum CliRunResult: String, Sendable {
    case completed = "Completed"
    case notFound = "NotFound"
    case startFailed = "StartFailed"
    case stillRunning = "StillRunning"
}

public enum RenewalOutcome: String, Sendable {
    /// The stored login is valid again.
    case renewed = "Renewed"
    /// Claude Code ran, but the stored login is still expired.
    case notRenewed = "NotRenewed"
    case cliNotFound = "CliNotFound"
    case startFailed = "StartFailed"
    /// Claude Code has not finished yet. It is never killed: that could cost the user their login.
    case stillRunning = "StillRunning"
    /// A recent attempt failed; waiting before the next one.
    case waiting = "Waiting"
}

/// Gets an expired login renewed by running Claude Code, which renews its own token (FR-17, ADR-014).
/// Success is judged by the stored login's expiry, never by the exit code.
public actor TokenRenewer {
    private static let maxWait: TimeInterval = 30 * 60

    private let runClaudeCode: @Sendable () async -> CliRunResult
    private let now: @Sendable () -> Date
    private var notBefore = Date.distantPast
    private var failures = 0

    public init(now: @escaping @Sendable () -> Date = { Date() },
                runClaudeCode: @escaping @Sendable () async -> CliRunResult) {
        self.now = now
        self.runClaudeCode = runClaudeCode
    }

    /// - Parameters:
    ///   - userRequested: the user pressed refresh, so don't wait out the retry delay.
    ///   - reread: reads the stored login again after the run.
    /// - Returns: the outcome and the login as it is after the run (nil when nothing was run).
    public func renew(userRequested: Bool,
                      reread: @Sendable () async -> CredentialReadResult) async -> (RenewalOutcome, CredentialReadResult?) {
        if !userRequested && now() < notBefore { return (.waiting, nil) }

        let run = await runClaudeCode()
        let login = await reread()
        if let current = login.credentials, !current.isExpired(now: now()) {
            failures = 0
            notBefore = .distantPast
            return (.renewed, login)
        }

        failures += 1
        notBefore = now().addingTimeInterval(Self.retryDelay(failures: failures))
        switch run {
        case .completed: return (.notRenewed, login)
        case .notFound: return (.cliNotFound, login)
        case .startFailed: return (.startFailed, login)
        case .stillRunning: return (.stillRunning, login)
        }
    }

    /// 2, 4, 8, 16, then 30 minutes.
    static func retryDelay(failures: Int) -> TimeInterval {
        min(pow(2, Double(min(max(failures, 1), 5))) * 60, maxWait)
    }
}
