namespace ClaudeUsageTray.Core.Credentials;

/// <summary>
/// Where the Claude Code CLI lives and how it is asked to renew its own login (FR-17, ADR-014).
/// Starting the process is the app's job; this only decides what to start.
/// </summary>
public static class ClaudeCodeCli
{
    /// <summary>
    /// "/usage" makes no model call, so it costs no usage. The budget cap only matters for a
    /// version that doesn't know the command and would send it as a prompt.
    /// </summary>
    public static readonly IReadOnlyList<string> RenewArguments =
    [
        "-p", "/usage",
        "--safe-mode",
        "--no-session-persistence",
        "--strict-mcp-config",
        "--max-budget-usd", "0.01",
    ];

    /// <summary>Removed from the child's environment: with these set it would not use (or renew) the stored login.</summary>
    public static readonly IReadOnlyList<string> IgnoredEnvVars =
    [
        "ANTHROPIC_API_KEY",
        "ANTHROPIC_AUTH_TOKEN",
        "ANTHROPIC_BASE_URL",
        "CLAUDE_CODE_OAUTH_TOKEN",
    ];

    // AnthropicClaude\claude.exe is the desktop app: starting it would open a window.
    private static readonly string[] SkippedPathFolders = ["AnthropicClaude", "WindowsApps"];

    /// <summary>Full path of claude.exe, or null when the CLI isn't installed.</summary>
    public static string? Find(Func<string, string?>? getEnv = null, Func<string, bool>? fileExists = null)
    {
        getEnv ??= Environment.GetEnvironmentVariable;
        fileExists ??= File.Exists;
        return Candidates(getEnv).FirstOrDefault(fileExists);
    }

    private static IEnumerable<string> Candidates(Func<string, string?> getEnv)
    {
        if (getEnv("USERPROFILE") is { Length: > 0 } home)
            yield return Path.Combine(home, ".local", "bin", "claude.exe");

        if (getEnv("APPDATA") is { Length: > 0 } appData)
            yield return Path.Combine(appData, "npm", "node_modules", "@anthropic-ai", "claude-code", "bin", "claude.exe");

        foreach (var entry in (getEnv("PATH") ?? "").Split(';', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
        {
            var dir = entry.Trim('"');
            if (!Path.IsPathFullyQualified(dir)) continue;
            if (dir.Split('\\', '/').Any(part => SkippedPathFolders.Contains(part, StringComparer.OrdinalIgnoreCase))) continue;
            yield return Path.Combine(dir, "claude.exe");
        }
    }
}
