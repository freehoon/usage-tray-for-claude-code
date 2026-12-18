namespace ClaudeUsageTray.Core.Credentials;

/// <summary>
/// The Claude Code OAuth login. Deliberately a class (not a record) so the compiler never
/// generates a ToString/PrintMembers that would print the access token (NFR-01).
/// The refresh token is intentionally not read at all (ADR-002).
/// </summary>
public sealed class OAuthCredentials
{
    public OAuthCredentials(string accessToken, DateTimeOffset? expiresAt, string? subscriptionType, string? rateLimitTier)
    {
        AccessToken = accessToken;
        ExpiresAt = expiresAt;
        SubscriptionType = subscriptionType;
        RateLimitTier = rateLimitTier;
    }

    public string AccessToken { get; }
    public DateTimeOffset? ExpiresAt { get; }
    public string? SubscriptionType { get; }
    public string? RateLimitTier { get; }

    /// <summary>Expired, with a 30 second safety margin for clock skew.</summary>
    public bool IsExpired(DateTimeOffset now) => ExpiresAt is { } e && e <= now.AddSeconds(30);

    public override string ToString() =>
        $"OAuthCredentials(token=<redacted>, expiresAt={ExpiresAt:o}, subscription={SubscriptionType})";
}
