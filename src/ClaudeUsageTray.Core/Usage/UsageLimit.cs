namespace ClaudeUsageTray.Core.Usage;

/// <param name="Kind">API kind: session, weekly_all, weekly_scoped, … (or a legacy key mapped to one of these).</param>
/// <param name="Label">Display name, e.g. "Session (5hr)", "Fable limit".</param>
/// <param name="Percent">Rounded percent shown as text.</param>
/// <param name="PercentPrecise">Percent with decimals, used for the bar length.</param>
/// <param name="Severity">normal / warning / critical (API value, lower-case).</param>
public sealed record UsageLimit(
    string Kind,
    string Label,
    int Percent,
    double PercentPrecise,
    DateTimeOffset? ResetsAt,
    string Severity)
{
    public bool IsCritical =>
        Percent >= 100 || string.Equals(Severity, "critical", StringComparison.OrdinalIgnoreCase);
}
