using System.Text.Json;
using ClaudeUsageTray.Core.Internal;

namespace ClaudeUsageTray.Core.Account;

/// <summary>Reads <c>oauthAccount</c> from Claude Code's global config (<c>.claude.json</c>).</summary>
public static class AccountReader
{
    /// <returns>null when the file is missing, unreadable or has no oauthAccount.</returns>
    public static AccountInfo? Read(string globalConfigPath)
    {
        try
        {
            if (!File.Exists(globalConfigPath)) return null;
            return Parse(SharedFile.ReadAllText(globalConfigPath));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    public static AccountInfo? Parse(string json)
    {
        try
        {
            using var doc = JsonDocument.Parse(json, Json.DocumentOptions);
            if (doc.RootElement.Obj("oauthAccount") is not { } a) return null;

            var name = a.Str("displayName");
            if (string.IsNullOrWhiteSpace(name)) name = a.Str("fullName");

            return new AccountInfo(
                string.IsNullOrWhiteSpace(name) ? null : name,
                a.Str("emailAddress"),
                a.Str("organizationName"),
                Plan: null);
        }
        catch (JsonException)
        {
            return null;
        }
    }
}
