using System.Text.Json;

namespace ClaudeUsageTray.Infrastructure;

internal sealed class AppSettings
{
    public static readonly int[] AllowedIntervals = [1, 2, 5, 10, 15];

    public int RefreshIntervalMinutes { get; set; } = 5;

    /// <summary>The "still running in the tray" balloon is shown only once.</summary>
    public bool TrayHintShown { get; set; }

    public void Normalize()
    {
        if (!AllowedIntervals.Contains(RefreshIntervalMinutes)) RefreshIntervalMinutes = 5;
    }
}

internal static class SettingsStore
{
    private static readonly JsonSerializerOptions Options = new() { WriteIndented = true };

    public static AppSettings Load()
    {
        try
        {
            if (File.Exists(AppPaths.SettingsFile))
            {
                var settings = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(AppPaths.SettingsFile), Options);
                if (settings is not null)
                {
                    settings.Normalize();
                    return settings;
                }
            }
        }
        catch (Exception ex)
        {
            Log.Warn($"Settings unreadable, using defaults: {ex.GetType().Name}");
        }
        return new AppSettings();
    }

    public static void Save(AppSettings settings)
    {
        try
        {
            Directory.CreateDirectory(AppPaths.SettingsDir);
            var temp = AppPaths.SettingsFile + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(settings, Options));
            File.Move(temp, AppPaths.SettingsFile, overwrite: true);
        }
        catch (Exception ex)
        {
            Log.Error("Saving settings failed", ex);
        }
    }
}
