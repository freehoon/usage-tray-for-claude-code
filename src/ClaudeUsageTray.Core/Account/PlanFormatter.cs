namespace ClaudeUsageTray.Core.Account;

public static class PlanFormatter
{
    /// <summary>"pro" → "Pro", "max" + "default_claude_max_20x" → "Max 20x".</summary>
    public static string? Format(string? subscriptionType, string? rateLimitTier)
    {
        if (string.IsNullOrWhiteSpace(subscriptionType)) return null;

        var s = subscriptionType.Trim().ToLowerInvariant();
        if (s == "max" && rateLimitTier is { } tier)
        {
            if (tier.Contains("20x", StringComparison.OrdinalIgnoreCase)) return "Max 20x";
            if (tier.Contains("5x", StringComparison.OrdinalIgnoreCase)) return "Max 5x";
        }

        return s switch
        {
            "pro" => "Pro",
            "max" => "Max",
            "team" => "Team",
            "enterprise" => "Enterprise",
            "free" => "Free",
            _ => char.ToUpperInvariant(s[0]) + s[1..],
        };
    }
}
