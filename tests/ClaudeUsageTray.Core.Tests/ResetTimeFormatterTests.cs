using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core.Tests;

public class ResetTimeFormatterTests
{
    [Fact] // FR-04: same day → time only; rounds 17:29:59.76 up to 5:30 PM
    public void Same_day_shows_time_only()
    {
        var resetsAt = new DateTimeOffset(2026, 12, 3, 8, 29, 59, 760, TimeSpan.Zero);
        Assert.Equal("Resets at 5:30 PM", ResetTimeFormatter.Format(resetsAt, TestData.Now, TestData.Seoul));
    }

    [Fact] // FR-04: other day → weekday, month, day — exactly as in the reference image
    public void Other_day_shows_weekday_and_date()
    {
        var resetsAt = new DateTimeOffset(2026, 12, 7, 6, 59, 59, 760, TimeSpan.Zero);
        Assert.Equal("Resets Mon, Dec 7 at 4:00 PM", ResetTimeFormatter.Format(resetsAt, TestData.Now, TestData.Seoul));
    }

    [Fact]
    public void Day_boundary_is_evaluated_in_the_target_time_zone()
    {
        // 15:30 UTC on Dec 3 is 00:30 KST on Dec 4 → not "today" in Seoul.
        var resetsAt = new DateTimeOffset(2026, 12, 3, 15, 30, 0, TimeSpan.Zero);
        Assert.Equal("Resets Fri, Dec 4 at 12:30 AM", ResetTimeFormatter.Format(resetsAt, TestData.Now, TestData.Seoul));
    }

    [Fact]
    public void Missing_reset_time_gives_empty_text()
    {
        Assert.Equal("", ResetTimeFormatter.Format(null, TestData.Now, TestData.Seoul));
    }

    [Fact]
    public void Clock_format()
    {
        Assert.Equal("1:57 PM", ResetTimeFormatter.FormatClock(TestData.Now, TestData.Seoul));
    }

    [Theory]
    [InlineData(29, 0, 29)]
    [InlineData(29, 30, 30)]
    [InlineData(29, 59, 30)]
    public void Rounds_to_nearest_minute(int minute, int second, int expectedMinute)
    {
        var t = new DateTimeOffset(2026, 12, 3, 8, minute, second, TimeSpan.Zero);
        Assert.Equal(expectedMinute, ResetTimeFormatter.RoundToMinute(t).Minute);
    }
}
