using System.Globalization;

namespace ClaudeUsageTray.Core.Usage;

public static class ResetTimeFormatter
{
    private static readonly CultureInfo En = CultureInfo.GetCultureInfo("en-US");

    /// <summary>
    /// "Resets at 5:30 PM" when the reset is later today (in <paramref name="timeZone"/>),
    /// otherwise "Resets Mon, Dec 7 at 4:00 PM". Rounded to the nearest minute, because the API
    /// reports e.g. 08:29:59.76Z for a 08:30 reset.
    /// </summary>
    public static string Format(DateTimeOffset? resetsAt, DateTimeOffset now, TimeZoneInfo timeZone)
    {
        if (resetsAt is null) return string.Empty;

        var local = TimeZoneInfo.ConvertTime(RoundToMinute(resetsAt.Value), timeZone);
        var localNow = TimeZoneInfo.ConvertTime(now, timeZone);
        var time = local.ToString("h:mm tt", En);

        return local.Date == localNow.Date
            ? $"Resets at {time}"
            : $"Resets {local.ToString("ddd, MMM d", En)} at {time}";
    }

    /// <summary>"4:57 PM" in the given zone.</summary>
    public static string FormatClock(DateTimeOffset value, TimeZoneInfo timeZone) =>
        TimeZoneInfo.ConvertTime(value, timeZone).ToString("h:mm tt", En);

    internal static DateTimeOffset RoundToMinute(DateTimeOffset t)
    {
        var ticks = (t.Ticks + TimeSpan.TicksPerMinute / 2) / TimeSpan.TicksPerMinute * TimeSpan.TicksPerMinute;
        return new DateTimeOffset(ticks, t.Offset);
    }
}
