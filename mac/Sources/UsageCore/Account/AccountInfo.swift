import Foundation

public struct AccountInfo: Equatable, Sendable {
    public var displayName: String?
    public var email: String?
    public var organizationName: String?
    public var plan: String?

    public init(displayName: String?, email: String?, organizationName: String?, plan: String?) {
        self.displayName = displayName
        self.email = email
        self.organizationName = organizationName
        self.plan = plan
    }

    public func withPlan(_ newPlan: String?) -> AccountInfo {
        var copy = self
        copy.plan = newPlan ?? plan
        return copy
    }

    /// "f***@gmail.com" — for reports and logs.
    public static func maskEmail(_ email: String?) -> String? {
        guard let email, !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return email }
        guard let at = email.firstIndex(of: "@"), at != email.startIndex else { return "***" }
        return String(email[email.startIndex]) + "***" + String(email[at...])
    }

    /// Masks every e-mail address inside free text (e.g. "x@y.com's Organization").
    public static func maskEmailsIn(_ text: String?) -> String? {
        guard let text, !text.isEmpty else { return text }
        guard let regex = try? NSRegularExpression(pattern: #"[^\s@'"]+@[^\s@'"]+\.[^\s@'"]+"#) else { return text }

        var result = text
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        for match in matches.reversed() {
            guard let range = Range(match.range, in: result) else { continue }
            result.replaceSubrange(range, with: maskEmail(String(result[range])) ?? "***")
        }
        return result
    }
}
