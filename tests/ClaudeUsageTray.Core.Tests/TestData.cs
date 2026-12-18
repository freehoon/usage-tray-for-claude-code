namespace ClaudeUsageTray.Core.Tests;

internal static class TestData
{
    public static string FixturePath(string name) => Path.Combine(AppContext.BaseDirectory, "Fixtures", name);

    public static string Fixture(string name) => File.ReadAllText(FixturePath(name));

    public static TimeZoneInfo Seoul => TimeZoneInfo.FindSystemTimeZoneById("Korea Standard Time");

    /// <summary>2026-12-03 13:57 KST — the moment the live fixture was captured.</summary>
    public static readonly DateTimeOffset Now = new(2026, 12, 3, 13, 57, 0, TimeSpan.FromHours(9));
}
