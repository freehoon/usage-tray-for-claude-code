import Foundation

/// The Claude Code OAuth login. A class with hand-written descriptions and an empty mirror, so
/// print/dump/string interpolation can never show the access token (NFR-01).
/// The refresh token is deliberately not kept at all (ADR-002).
public final class OAuthCredentials: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public let accessToken: String
    public let expiresAt: Date?
    public let subscriptionType: String?
    public let rateLimitTier: String?

    public init(accessToken: String, expiresAt: Date?, subscriptionType: String?, rateLimitTier: String?) {
        self.accessToken = accessToken
        self.expiresAt = expiresAt
        self.subscriptionType = subscriptionType
        self.rateLimitTier = rateLimitTier
    }

    /// Expired, with a 30 second safety margin for clock skew.
    public func isExpired(now: Date) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now.addingTimeInterval(30)
    }

    public var description: String {
        let expiry = expiresAt.map { ISO8601DateFormatter().string(from: $0) } ?? "nil"
        return "OAuthCredentials(token=<redacted>, expiresAt=\(expiry), subscription=\(subscriptionType ?? "nil"))"
    }

    public var debugDescription: String { description }

    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .class) }
}
