using System.Text.Json;
using ClaudeUsageTray.Core.Internal;

namespace ClaudeUsageTray.Core.Credentials;

public enum CredentialStatus
{
    Ok,
    FileNotFound,
    NoOAuthEntry,
    Unreadable,
}

public sealed class CredentialReadResult
{
    public CredentialReadResult(CredentialStatus status, OAuthCredentials? credentials = null, string? error = null)
    {
        Status = status;
        Credentials = credentials;
        Error = error;
    }

    public CredentialStatus Status { get; }
    public OAuthCredentials? Credentials { get; }

    /// <summary>Diagnostic text. Never contains file content.</summary>
    public string? Error { get; }

    public override string ToString() => $"CredentialReadResult({Status}, {Credentials}, {Error})";
}

/// <summary>Reads <c>.credentials.json</c> without ever writing to it.</summary>
public static class CredentialReader
{
    public static CredentialReadResult Read(string path)
    {
        if (!File.Exists(path)) return new(CredentialStatus.FileNotFound);

        string text;
        try
        {
            text = SharedFile.ReadAllText(path);
        }
        catch (FileNotFoundException)
        {
            return new(CredentialStatus.FileNotFound);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return new(CredentialStatus.Unreadable, error: ex.GetType().Name);
        }

        return Parse(text);
    }

    public static CredentialReadResult Parse(string json)
    {
        try
        {
            using var doc = JsonDocument.Parse(json, Json.DocumentOptions);
            if (doc.RootElement.Obj("claudeAiOauth") is not { } oauth)
                return new(CredentialStatus.NoOAuthEntry);

            var token = oauth.Str("accessToken");
            if (string.IsNullOrWhiteSpace(token))
                return new(CredentialStatus.NoOAuthEntry);

            DateTimeOffset? expiresAt = oauth.Long("expiresAt") is { } ms
                ? DateTimeOffset.FromUnixTimeMilliseconds(ms)
                : null;

            return new(CredentialStatus.Ok, new OAuthCredentials(
                token,
                expiresAt,
                oauth.Str("subscriptionType"),
                oauth.Str("rateLimitTier")));
        }
        catch (JsonException ex)
        {
            // Only position info: JsonException messages can quote file content.
            return new(CredentialStatus.Unreadable, error: $"Invalid JSON (line {ex.LineNumber})");
        }
    }
}
