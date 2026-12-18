namespace ClaudeUsageTray.Infrastructure;

/// <summary>Where this app keeps its own files (docs/02-design.md §3.3).</summary>
internal static class AppPaths
{
    public const string AppName = "ClaudeUsageTray";
    public const string DataDirEnvVar = "CLAUDE_USAGE_TRAY_DATA_DIR";

    private static string? Override =>
        Environment.GetEnvironmentVariable(DataDirEnvVar) is { Length: > 0 } d ? Path.GetFullPath(d) : null;

    /// <summary>Roaming: settings.</summary>
    public static string SettingsDir => Override ?? Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), AppName);

    /// <summary>Local: cache, logs, self-test output.</summary>
    public static string LocalDir => Override ?? Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), AppName);

    public static string SettingsFile => Path.Combine(SettingsDir, "settings.json");
    public static string CacheFile => Path.Combine(LocalDir, "last-usage.json");
    public static string LogDir => Path.Combine(LocalDir, "logs");

    public static string ExePath => Environment.ProcessPath ?? Path.Combine(AppContext.BaseDirectory, AppName + ".exe");

    public static string Version =>
        typeof(AppPaths).Assembly.GetName().Version is { } v ? $"{v.Major}.{v.Minor}.{v.Build}" : "0.0.0";
}
