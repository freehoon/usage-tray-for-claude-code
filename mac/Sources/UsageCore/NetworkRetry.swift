import Foundation

/// One extra fetch after a network error, so a hiccup right after waking up doesn't leave old
/// values on screen for a whole refresh interval (FR-11, docs/02-design.md §10.10).
public enum NetworkRetry {
    /// Automatic calls stay at least this far apart (NFR-02).
    public static let delay: TimeInterval = 60

    /// - Parameters:
    ///   - alreadyRetried: an earlier error of the same streak has used the extra fetch.
    ///   - nextScheduledIn: time until the regular refresh; nil if there is none.
    public static func shouldRetry(after status: UsageStatus, alreadyRetried: Bool, nextScheduledIn: TimeInterval?) -> Bool {
        guard status == .networkError, !alreadyRetried else { return false }
        guard let nextScheduledIn else { return true }
        return nextScheduledIn >= 2 * delay
    }
}
