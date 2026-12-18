namespace ClaudeUsageTray.Core;

/// <summary>
/// Locations of the files Claude Code writes. All of them are read-only for this app (ADR-002).
/// </summary>
public sealed record ClaudePaths(string ConfigDir, string CredentialsFile, string GlobalConfigFile)
{
    public const string ConfigDirEnvVar = "CLAUDE_CONFIG_DIR";

    /// <param name="getEnv">Injectable for tests; defaults to the process environment.</param>
    /// <param name="userProfile">Injectable for tests; defaults to %USERPROFILE%.</param>
    public static ClaudePaths Resolve(Func<string, string?>? getEnv = null, string? userProfile = null)
    {
        getEnv ??= Environment.GetEnvironmentVariable;
        userProfile ??= Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

        var custom = getEnv(ConfigDirEnvVar);
        if (!string.IsNullOrWhiteSpace(custom))
        {
            var dir = Environment.ExpandEnvironmentVariables(custom.Trim());
            return new ClaudePaths(
                dir,
                Path.Combine(dir, ".credentials.json"),
                Path.Combine(dir, ".claude.json"));
        }

        var configDir = Path.Combine(userProfile, ".claude");
        return new ClaudePaths(
            configDir,
            Path.Combine(configDir, ".credentials.json"),
            Path.Combine(userProfile, ".claude.json"));
    }
}
