using System.Text.Json;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core.Tests;

public class UsageParserTests
{
    [Fact] // FR-01, FR-03
    public void Live_response_yields_the_three_rows_of_the_reference_image()
    {
        var limits = UsageParser.Parse(TestData.Fixture("usage-live-2026-12-03.json"));

        Assert.Collection(limits,
            l =>
            {
                Assert.Equal("session", l.Kind);
                Assert.Equal("Session (5hr)", l.Label);
                Assert.Equal(15, l.Percent);
                Assert.Equal(14.5, l.PercentPrecise, 3);
                Assert.Equal(new DateTimeOffset(2026, 12, 3, 8, 29, 59, 760, TimeSpan.Zero), l.ResetsAt!.Value, TimeSpan.FromMilliseconds(1));
            },
            l =>
            {
                Assert.Equal("weekly_all", l.Kind);
                Assert.Equal("Weekly (7 day)", l.Label);
                Assert.Equal(56, l.Percent);
            },
            l =>
            {
                Assert.Equal("weekly_scoped", l.Kind);
                Assert.Equal("Fable limit", l.Label);
                Assert.Equal(75, l.Percent);
                Assert.Equal("warning", l.Severity);
                Assert.False(l.IsCritical);
            });
    }

    [Fact] // FR-01 fallback
    public void Legacy_shape_without_limits_array_is_supported()
    {
        var limits = UsageParser.Parse(TestData.Fixture("usage-legacy.json"));

        Assert.Equal(["Session (5hr)", "Weekly (7 day)", "Opus limit"], limits.Select(l => l.Label));
        Assert.Equal([42, 61, 12], limits.Select(l => l.Percent));
        Assert.Equal(61.4, limits[1].PercentPrecise, 3);
    }

    [Fact] // NFR-03
    public void Edge_cases_are_tolerated_and_unknown_kinds_still_shown()
    {
        var limits = UsageParser.Parse(TestData.Fixture("usage-critical.json"));

        Assert.Equal(4, limits.Count); // entry without percent and non-object entry are skipped
        Assert.True(limits[0].IsCritical);
        Assert.Equal("Cowork limit", limits[2].Label);       // surface-scoped
        Assert.Equal("Monthly credits", limits[3].Label);    // unknown kind, prettified
        Assert.Null(limits[3].ResetsAt);
        Assert.Equal(5, limits[3].PercentPrecise, 3);         // falls back to percent
    }

    [Fact]
    public void Empty_response_gives_no_rows()
    {
        Assert.Empty(UsageParser.Parse(TestData.Fixture("usage-empty.json")));
        Assert.Empty(UsageParser.Parse("{}"));
    }

    [Fact] // FR-12 ParseError path
    public void Non_object_json_and_garbage_throw_parse_errors()
    {
        Assert.Throws<UsageFormatException>(() => UsageParser.Parse("[1,2,3]"));
        Assert.ThrowsAny<JsonException>(() => UsageParser.Parse("<html>Bad gateway</html>"));
    }

    [Fact]
    public void Percent_is_rounded_half_away_from_zero()
    {
        var limits = UsageParser.Parse("""{"limits":[{"kind":"session","percent_precise":14.5}]}""");
        Assert.Equal(15, limits[0].Percent);
    }

    [Theory]
    [InlineData("weekly_scoped", "Weekly scoped")]
    [InlineData("x", "X")]
    [InlineData("_", "Limit")]
    public void Prettify(string kind, string expected) => Assert.Equal(expected, UsageParser.Prettify(kind));
}
