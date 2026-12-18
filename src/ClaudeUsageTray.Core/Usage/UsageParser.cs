using System.Text.Json;
using ClaudeUsageTray.Core.Internal;

namespace ClaudeUsageTray.Core.Usage;

public sealed class UsageFormatException(string message) : Exception(message);

/// <summary>
/// Parses the <c>/api/oauth/usage</c> response. The endpoint is undocumented, so the parser is
/// deliberately tolerant: missing fields are skipped, unknown kinds are still shown (NFR-03).
/// </summary>
public static class UsageParser
{
    private static readonly (string Key, string Kind, string Label)[] LegacyKeys =
    [
        ("five_hour", "session", "Session (5hr)"),
        ("seven_day", "weekly_all", "Weekly (7 day)"),
        ("seven_day_opus", "weekly_scoped", "Opus limit"),
        ("seven_day_sonnet", "weekly_scoped", "Sonnet limit"),
    ];

    /// <exception cref="JsonException">Body is not JSON.</exception>
    /// <exception cref="UsageFormatException">Body is JSON but not an object.</exception>
    public static IReadOnlyList<UsageLimit> Parse(string json)
    {
        using var doc = JsonDocument.Parse(json, Json.DocumentOptions);
        var root = doc.RootElement;
        if (root.ValueKind != JsonValueKind.Object)
            throw new UsageFormatException($"Expected a JSON object but got {root.ValueKind}.");

        if (root.TryGetProperty("limits", out var limits)
            && limits.ValueKind == JsonValueKind.Array
            && limits.GetArrayLength() > 0)
        {
            var parsed = ParseLimitsArray(limits);
            if (parsed.Count > 0) return parsed;
        }

        return ParseLegacy(root);
    }

    private static List<UsageLimit> ParseLimitsArray(JsonElement array)
    {
        var result = new List<UsageLimit>();
        foreach (var item in array.EnumerateArray())
        {
            if (item.ValueKind != JsonValueKind.Object) continue;

            var percent = item.Num("percent");
            var precise = item.Num("percent_precise") ?? percent;
            if (precise is null) continue;

            var kind = item.Str("kind") ?? "unknown";
            result.Add(new UsageLimit(
                kind,
                LabelFor(kind, item),
                (int)Math.Round(percent ?? precise.Value, MidpointRounding.AwayFromZero),
                precise.Value,
                item.Date("resets_at"),
                (item.Str("severity") ?? "normal").ToLowerInvariant()));
        }
        return result;
    }

    private static List<UsageLimit> ParseLegacy(JsonElement root)
    {
        var result = new List<UsageLimit>();
        foreach (var (key, kind, label) in LegacyKeys)
        {
            if (root.Obj(key) is not { } window) continue;
            if (window.Num("utilization") is not { } utilization) continue;

            var precise = window.Num("utilization_precise") ?? utilization;
            result.Add(new UsageLimit(
                kind,
                label,
                (int)Math.Round(utilization, MidpointRounding.AwayFromZero),
                precise,
                window.Date("resets_at"),
                "normal"));
        }
        return result;
    }

    internal static string LabelFor(string kind, JsonElement item) => kind switch
    {
        "session" => "Session (5hr)",
        "weekly_all" => "Weekly (7 day)",
        _ => ScopedLabel(item) ?? Prettify(kind),
    };

    private static string? ScopedLabel(JsonElement item)
    {
        if (item.Obj("scope") is not { } scope) return null;

        string? name = null;
        if (scope.Obj("model") is { } model) name = model.Str("display_name") ?? model.Str("id");
        if (string.IsNullOrWhiteSpace(name)) name = NameOf(scope, "surface");

        return string.IsNullOrWhiteSpace(name) ? null : $"{name} limit";
    }

    private static string? NameOf(JsonElement scope, string property)
    {
        if (!scope.TryGetProperty(property, out var v)) return null;
        return v.ValueKind switch
        {
            JsonValueKind.String => v.GetString(),
            JsonValueKind.Object => v.Str("display_name") ?? v.Str("name"),
            _ => null,
        };
    }

    /// <summary>"weekly_scoped" → "Weekly scoped".</summary>
    internal static string Prettify(string kind)
    {
        var text = kind.Replace('_', ' ').Trim();
        if (text.Length == 0) return "Limit";
        return char.ToUpperInvariant(text[0]) + text[1..];
    }
}
