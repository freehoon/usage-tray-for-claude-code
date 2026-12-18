using ClaudeUsageTray.Core.Account;
using ClaudeUsageTray.Core.Credentials;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core;

public enum UsageStatus
{
    Loading,
    Ok,
    NotLoggedIn,
    TokenExpired,
    Unauthorized,
    Forbidden,
    RateLimited,
    NetworkError,
    ApiError,
    ParseError,
}

/// <summary>Result of a single probe (credentials → API → parse).</summary>
public sealed record ProbeResult(
    UsageStatus Status,
    IReadOnlyList<UsageLimit> Limits,
    AccountInfo? Account,
    string? RawJson = null,
    TimeSpan? RetryAfter = null,
    string? Detail = null,
    int? HttpStatus = null,
    CredentialReadResult? Credentials = null,
    TimeSpan? Duration = null);

/// <summary>What the UI shows. On failure, <see cref="Limits"/> keeps the last good values.</summary>
public sealed record UsageState(
    UsageStatus Status,
    IReadOnlyList<UsageLimit> Limits,
    AccountInfo? Account,
    DateTimeOffset? DataFetchedAt,
    DateTimeOffset? CheckedAt,
    TimeSpan? RetryAfter = null,
    string? Detail = null)
{
    public static UsageState Initial(AccountInfo? account) =>
        new(UsageStatus.Loading, [], account, null, null);

    /// <summary>Showing values from an earlier successful fetch while the latest attempt failed.</summary>
    public bool IsStale => Status != UsageStatus.Ok && Status != UsageStatus.Loading && Limits.Count > 0;

    public bool IsLoggedIn => Status is not (UsageStatus.NotLoggedIn);
}

public static class StatusText
{
    /// <summary>User-facing (Korean) message for a status, or null when nothing needs saying.</summary>
    public static string? For(UsageStatus status, TimeSpan? retryAfter = null) => status switch
    {
        UsageStatus.Ok => null,
        UsageStatus.Loading => "사용량을 불러오는 중…",
        UsageStatus.NotLoggedIn => "Claude Code 로그인 정보가 없습니다. 터미널에서 claude를 실행해 /login 하세요.",
        UsageStatus.TokenExpired => "로그인 토큰이 만료되었습니다. Claude Code나 Claude 앱을 실행하면 자동으로 갱신됩니다.",
        UsageStatus.Unauthorized => "인증이 거부되었습니다(401). Claude Code에서 다시 로그인하세요.",
        UsageStatus.Forbidden => "이 계정으로는 사용량을 조회할 수 없습니다(403).",
        UsageStatus.RateLimited => retryAfter is { } r
            ? $"요청이 많아 {FormatWait(r)} 후 다시 시도합니다."
            : "요청이 많아 잠시 후 다시 시도합니다.",
        UsageStatus.NetworkError => "사용량 서버에 연결할 수 없습니다. 네트워크를 확인하세요.",
        UsageStatus.ApiError => "사용량 서버 오류입니다. 잠시 후 다시 시도합니다.",
        UsageStatus.ParseError => "사용량 응답 형식을 해석하지 못했습니다. 앱 업데이트가 필요할 수 있습니다.",
        _ => status.ToString(),
    };

    public static string FormatWait(TimeSpan span)
    {
        if (span.TotalSeconds < 60) return $"{Math.Max(1, (int)Math.Ceiling(span.TotalSeconds))}초";
        if (span.TotalMinutes < 60) return $"{(int)Math.Ceiling(span.TotalMinutes)}분";
        return $"{(int)span.TotalHours}시간 {span.Minutes}분";
    }
}
