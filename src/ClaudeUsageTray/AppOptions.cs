using System.Globalization;
using ClaudeUsageTray.Core;

namespace ClaudeUsageTray;

internal enum AppMode
{
    Normal,
    SelfTest,
    Snapshot,
}

/// <summary>Command line options. See docs/02-design.md §8.</summary>
internal sealed class AppOptions
{
    public AppMode Mode { get; private set; } = AppMode.Normal;
    public bool Background { get; private set; }
    public bool ShowFlyout { get; private set; }
    public string? FixturePath { get; private set; }
    public UsageStatus? Simulate { get; private set; }
    public string? OutPath { get; private set; }
    public string? SnapshotPath { get; private set; }
    public string SnapshotTarget { get; private set; } = "card";
    public DateTimeOffset? Now { get; private set; }
    public TimeZoneInfo? TimeZone { get; private set; }
    public double Scale { get; private set; } = 1.0;
    public List<string> Errors { get; } = [];

    public bool IsFixtureMode => FixturePath is not null || Simulate is not null;

    public static AppOptions Parse(IReadOnlyList<string> args)
    {
        var o = new AppOptions();
        for (var i = 0; i < args.Count; i++)
        {
            var arg = args[i];
            string? Next()
            {
                if (i + 1 < args.Count) return args[++i];
                o.Errors.Add($"{arg} requires a value");
                return null;
            }

            switch (arg.ToLowerInvariant())
            {
                case "--background":
                    o.Background = true;
                    break;
                case "--show-flyout":
                    o.ShowFlyout = true;
                    break;
                case "--fixture":
                    o.FixturePath = Full(Next());
                    break;
                case "--simulate":
                    var s = Next();
                    if (s is not null && Enum.TryParse<UsageStatus>(s, ignoreCase: true, out var status)) o.Simulate = status;
                    else o.Errors.Add($"Unknown --simulate status: {s}");
                    break;
                case "--selftest":
                    o.Mode = AppMode.SelfTest;
                    break;
                case "--out":
                    o.OutPath = Full(Next());
                    break;
                case "--snapshot":
                    o.Mode = AppMode.Snapshot;
                    o.SnapshotPath = Full(Next());
                    break;
                case "--target":
                    o.SnapshotTarget = (Next() ?? "card").ToLowerInvariant();
                    break;
                case "--now":
                    var n = Next();
                    if (DateTimeOffset.TryParse(n, CultureInfo.InvariantCulture, DateTimeStyles.None, out var now)) o.Now = now;
                    else o.Errors.Add($"Invalid --now: {n}");
                    break;
                case "--tz":
                    var tz = Next();
                    try { if (tz is not null) o.TimeZone = TimeZoneInfo.FindSystemTimeZoneById(tz); }
                    catch (Exception) { o.Errors.Add($"Unknown time zone: {tz}"); }
                    break;
                case "--scale":
                    var sc = Next();
                    if (double.TryParse(sc, NumberStyles.Float, CultureInfo.InvariantCulture, out var scale) && scale is > 0 and <= 4) o.Scale = scale;
                    else o.Errors.Add($"Invalid --scale: {sc}");
                    break;
                default:
                    o.Errors.Add($"Unknown argument: {arg}");
                    break;
            }
        }
        return o;
    }

    private static string? Full(string? path) => path is null ? null : Path.GetFullPath(path);
}
