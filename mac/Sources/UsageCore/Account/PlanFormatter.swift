import Foundation

public enum PlanFormatter {
    /// "pro" → "Pro", "max" + "default_claude_max_20x" → "Max 20x".
    public static func format(subscriptionType: String?, rateLimitTier: String?) -> String? {
        guard let raw = subscriptionType?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }

        let plan = raw.lowercased()
        if plan == "max", let tier = rateLimitTier?.lowercased() {
            if tier.contains("20x") { return "Max 20x" }
            if tier.contains("5x") { return "Max 5x" }
        }

        switch plan {
        case "pro": return "Pro"
        case "max": return "Max"
        case "team": return "Team"
        case "enterprise": return "Enterprise"
        case "free": return "Free"
        default: return plan.prefix(1).uppercased() + plan.dropFirst()
        }
    }
}
