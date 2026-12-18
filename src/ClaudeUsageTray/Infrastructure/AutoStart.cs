using Microsoft.Win32;

namespace ClaudeUsageTray.Infrastructure;

internal interface IAutoStart
{
    bool IsEnabled();
    void SetEnabled(bool enabled);
}

/// <summary>
/// HKCU Run entry (docs/02-design.md §7). The installer writes the same value name.
/// </summary>
internal sealed class RegistryAutoStart : IAutoStart
{
    public const string ValueName = "ClaudeUsageTray";
    private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ApprovedKey = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run";

    public static string Command => $"\"{AppPaths.ExePath}\" --background";

    public bool IsEnabled()
    {
        if (string.IsNullOrWhiteSpace(GetCommand())) return false;

        // Task Manager "Disable" leaves the Run value but marks it here (odd first byte = disabled).
        using var approved = Registry.CurrentUser.OpenSubKey(ApprovedKey);
        if (approved?.GetValue(ValueName) is byte[] { Length: > 0 } flags && (flags[0] & 1) == 1)
            return false;

        return true;
    }

    public void SetEnabled(bool enabled)
    {
        using var run = Registry.CurrentUser.CreateSubKey(RunKey, writable: true);
        if (enabled)
        {
            run.SetValue(ValueName, Command, RegistryValueKind.String);
            using var approved = Registry.CurrentUser.OpenSubKey(ApprovedKey, writable: true);
            approved?.DeleteValue(ValueName, throwOnMissingValue: false);
        }
        else
        {
            run.DeleteValue(ValueName, throwOnMissingValue: false);
        }
        Log.Info($"AutoStart set to {enabled}");
    }

    public static string? GetCommand()
    {
        using var run = Registry.CurrentUser.OpenSubKey(RunKey);
        return run?.GetValue(ValueName) as string;
    }

    /// <summary>
    /// If the Run value points at an exe that no longer exists (app moved/reinstalled elsewhere),
    /// point it at this exe. A value pointing at another existing exe is left alone.
    /// </summary>
    public void RepairIfBroken()
    {
        try
        {
            var command = GetCommand();
            if (string.IsNullOrWhiteSpace(command)) return;
            var exe = ExtractExe(command);
            if (exe is not null && !File.Exists(exe))
            {
                Log.Info("AutoStart target missing; repointing to current exe");
                SetEnabled(true);
            }
        }
        catch (Exception ex)
        {
            Log.Warn($"AutoStart repair failed: {ex.GetType().Name}");
        }
    }

    internal static string? ExtractExe(string command)
    {
        command = command.Trim();
        if (command.StartsWith('"'))
        {
            var end = command.IndexOf('"', 1);
            return end > 1 ? command[1..end] : null;
        }
        var space = command.IndexOf(' ');
        return space > 0 ? command[..space] : command;
    }
}

/// <summary>Used by --snapshot so renders don't depend on the machine's registry.</summary>
internal sealed class FakeAutoStart(bool enabled) : IAutoStart
{
    private bool _enabled = enabled;
    public bool IsEnabled() => _enabled;
    public void SetEnabled(bool enabled) => _enabled = enabled;
}
