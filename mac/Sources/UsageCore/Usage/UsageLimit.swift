import Foundation

public struct UsageLimit: Equatable, Sendable {
    /// API kind: session, weekly_all, weekly_scoped, … (or a legacy key mapped to one of these).
    public let kind: String
    /// Display name, e.g. "Session (5hr)", "Fable limit".
    public let label: String
    /// Rounded percent shown as text.
    public let percent: Int
    /// Percent with decimals, used for the bar length.
    public let percentPrecise: Double
    public let resetsAt: Date?
    /// normal / warning / critical (API value, lower-case).
    public let severity: String

    public init(kind: String, label: String, percent: Int, percentPrecise: Double, resetsAt: Date?, severity: String) {
        self.kind = kind
        self.label = label
        self.percent = percent
        self.percentPrecise = percentPrecise
        self.resetsAt = resetsAt
        self.severity = severity
    }

    public var isCritical: Bool { percent >= 100 || severity.lowercased() == "critical" }
}
