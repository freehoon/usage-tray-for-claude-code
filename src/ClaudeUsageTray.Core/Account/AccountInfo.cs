using System.Text.RegularExpressions;

namespace ClaudeUsageTray.Core.Account;

public sealed record AccountInfo(
    string? DisplayName,
    string? Email,
    string? OrganizationName,
    string? Plan)
{
    public AccountInfo WithPlan(string? plan) => this with { Plan = plan ?? Plan };

    /// <summary>"f***@gmail.com" — for reports and logs.</summary>
    public static string? MaskEmail(string? email)
    {
        if (string.IsNullOrWhiteSpace(email)) return email;
        var at = email.IndexOf('@');
        if (at <= 0) return "***";
        return email[0] + "***" + email[at..];
    }

    /// <summary>Masks every e-mail address inside free text (e.g. "x@y.com's Organization").</summary>
    public static string? MaskEmailsIn(string? text) =>
        string.IsNullOrEmpty(text)
            ? text
            : Regex.Replace(text, @"[^\s@'""]+@[^\s@'""]+\.[^\s@'""]+", m => MaskEmail(m.Value)!);
}
