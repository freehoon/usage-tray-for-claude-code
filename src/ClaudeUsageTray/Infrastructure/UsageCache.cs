using System.Text.Json;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Infrastructure;

/// <summary>
/// Last good API response (usage numbers only — the response contains no credentials),
/// so the UI has values immediately after a restart (NFR-06).
/// </summary>
internal sealed class UsageCache
{
    private sealed record Entry(DateTimeOffset FetchedAt, string RawJson);

    private readonly string _path;

    public UsageCache(string path) => _path = path;

    public (IReadOnlyList<UsageLimit> Limits, DateTimeOffset FetchedAt)? Load()
    {
        try
        {
            if (!File.Exists(_path)) return null;
            var entry = JsonSerializer.Deserialize<Entry>(File.ReadAllText(_path));
            if (entry is null || string.IsNullOrEmpty(entry.RawJson)) return null;
            return (UsageParser.Parse(entry.RawJson), entry.FetchedAt);
        }
        catch (Exception ex)
        {
            Log.Warn($"Usage cache unreadable: {ex.GetType().Name}");
            return null;
        }
    }

    public void Save(string rawJson, DateTimeOffset fetchedAt)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
            var temp = _path + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(new Entry(fetchedAt, rawJson)));
            File.Move(temp, _path, overwrite: true);
        }
        catch (Exception ex)
        {
            Log.Warn($"Saving usage cache failed: {ex.GetType().Name}");
        }
    }
}
