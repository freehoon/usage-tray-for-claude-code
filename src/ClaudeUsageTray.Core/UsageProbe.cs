using System.Diagnostics;
using ClaudeUsageTray.Core.Account;
using ClaudeUsageTray.Core.Credentials;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core;

/// <summary>
/// One read-only pass: read credentials → (expired: have Claude Code renew them) → read account → call API → parse.
/// Never refreshes the token itself and never writes to Claude Code's files (ADR-002, ADR-014).
/// </summary>
public sealed class UsageProbe
{
    private readonly ClaudePaths _paths;
    private readonly UsageApiClient _api;
    private readonly TimeProvider _time;
    private readonly TokenRenewer? _renewer;

    /// <param name="renewer">Null: an expired login is only reported (--selftest).</param>
    public UsageProbe(ClaudePaths paths, UsageApiClient api, TimeProvider? time = null, TokenRenewer? renewer = null)
    {
        _paths = paths;
        _api = api;
        _time = time ?? TimeProvider.System;
        _renewer = renewer;
    }

    public ClaudePaths Paths => _paths;

    /// <param name="userRequested">The user pressed refresh, so a renewal doesn't wait out its retry delay.</param>
    public async Task<ProbeResult> RunAsync(CancellationToken cancellationToken, bool userRequested = false)
    {
        var stopwatch = Stopwatch.StartNew();
        var credentials = CredentialReader.Read(_paths.CredentialsFile);
        RenewalOutcome? renewal = null;
        if (_renewer is not null && credentials.Credentials is { } stored && stored.IsExpired(_time.GetUtcNow()))
        {
            renewal = await _renewer.RenewAsync(() =>
            {
                credentials = CredentialReader.Read(_paths.CredentialsFile);
                return credentials.Credentials is { } current && !current.IsExpired(_time.GetUtcNow());
            }, userRequested, cancellationToken);
        }
        var renewalDetail = renewal is null ? null : $"renewal={renewal}";
        var account = ReadAccount(credentials);

        if (credentials.Status != CredentialStatus.Ok || credentials.Credentials is null)
        {
            return new ProbeResult(UsageStatus.NotLoggedIn, [], account,
                Detail: credentials.Status + (credentials.Error is null ? "" : $": {credentials.Error}"),
                Credentials: credentials, Duration: stopwatch.Elapsed);
        }

        var oauth = credentials.Credentials;
        if (oauth.IsExpired(_time.GetUtcNow()))
        {
            return new ProbeResult(UsageStatus.TokenExpired, [], account,
                Detail: $"expiresAt={oauth.ExpiresAt:o}" + (renewalDetail is null ? "" : $", {renewalDetail}"),
                Credentials: credentials, Duration: stopwatch.Elapsed);
        }

        var fetch = await _api.FetchAsync(oauth.AccessToken, cancellationToken);
        var status = fetch.Status switch
        {
            FetchStatus.Ok => UsageStatus.Ok,
            FetchStatus.Unauthorized => UsageStatus.Unauthorized,
            FetchStatus.Forbidden => UsageStatus.Forbidden,
            FetchStatus.RateLimited => UsageStatus.RateLimited,
            FetchStatus.NetworkError or FetchStatus.Timeout => UsageStatus.NetworkError,
            FetchStatus.ParseError => UsageStatus.ParseError,
            _ => UsageStatus.ApiError,
        };

        return new ProbeResult(status, fetch.Limits, account,
            RawJson: fetch.RawJson,
            RetryAfter: fetch.RetryAfter,
            Detail: fetch.Error ?? renewalDetail,
            HttpStatus: fetch.HttpStatus,
            Credentials: credentials,
            Duration: stopwatch.Elapsed);
    }

    private AccountInfo? ReadAccount(CredentialReadResult credentials)
    {
        var plan = PlanFormatter.Format(credentials.Credentials?.SubscriptionType, credentials.Credentials?.RateLimitTier);
        var account = AccountReader.Read(_paths.GlobalConfigFile);
        if (account is null) return plan is null ? null : new AccountInfo(null, null, null, plan);
        return account.WithPlan(plan);
    }

    /// <summary>Account only (no network) — used to show the account immediately at startup.</summary>
    public AccountInfo? ReadAccountOnly() => ReadAccount(CredentialReader.Read(_paths.CredentialsFile));
}
