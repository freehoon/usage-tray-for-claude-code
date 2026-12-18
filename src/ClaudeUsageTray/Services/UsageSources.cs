using System.Net;
using System.Net.Http;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Core.Account;
using ClaudeUsageTray.Core.Credentials;
using ClaudeUsageTray.Core.Usage;
using ClaudeUsageTray.Infrastructure;

namespace ClaudeUsageTray.Services;

internal interface IUsageSource
{
    /// <summary>Account info without a network call (for the first paint).</summary>
    AccountInfo? PeekAccount();

    /// <param name="userRequested">The user pressed refresh (FR-17: renew an expired login without waiting).</param>
    Task<ProbeResult> FetchAsync(bool userRequested, CancellationToken cancellationToken);
}

internal static class Http
{
    public static HttpClient Create() => new(new SocketsHttpHandler
    {
        PooledConnectionLifetime = TimeSpan.FromMinutes(15),
        AutomaticDecompression = DecompressionMethods.All,
    })
    {
        Timeout = TimeSpan.FromSeconds(20),
    };

    public static string UserAgent => $"ClaudeUsageTray/{AppPaths.Version}";
}

/// <summary>Real data: Claude Code credentials + usage API.</summary>
internal sealed class LiveUsageSource : IUsageSource, IDisposable
{
    private readonly HttpClient _http;
    private readonly UsageProbe _probe;

    public LiveUsageSource(ClaudePaths paths)
    {
        _http = Http.Create();
        _probe = new UsageProbe(paths, new UsageApiClient(_http, userAgent: Http.UserAgent),
            renewer: new TokenRenewer(new ClaudeCodeRunner().RunAsync));
    }

    public AccountInfo? PeekAccount() => _probe.ReadAccountOnly();

    public Task<ProbeResult> FetchAsync(bool userRequested, CancellationToken cancellationToken) =>
        _probe.RunAsync(cancellationToken, userRequested);

    public void Dispose() => _http.Dispose();
}

/// <summary>
/// --fixture / --simulate (ADR-006): no credentials, no network. The first fetch returns the
/// simulated status (if any); later fetches return the fixture data as Ok.
/// </summary>
internal sealed class FixtureUsageSource : IUsageSource
{
    private readonly string? _fixturePath;
    private UsageStatus? _simulate;

    public FixtureUsageSource(string? fixturePath, UsageStatus? simulate)
    {
        _fixturePath = fixturePath;
        _simulate = simulate;
    }

    public AccountInfo? PeekAccount() => _simulate == UsageStatus.NotLoggedIn ? null : SampleData.Account;

    public IReadOnlyList<UsageLimit> LoadLimits() =>
        _fixturePath is null ? [] : UsageParser.Parse(File.ReadAllText(_fixturePath));

    public async Task<ProbeResult> FetchAsync(bool userRequested, CancellationToken cancellationToken)
    {
        await Task.Delay(250, cancellationToken);

        var simulate = _simulate;
        _simulate = null;
        if (simulate is { } s && s != UsageStatus.Ok)
        {
            return new ProbeResult(s, [], s == UsageStatus.NotLoggedIn ? null : SampleData.Account,
                RetryAfter: s == UsageStatus.RateLimited ? TimeSpan.FromMinutes(2) : null,
                Detail: "simulated");
        }

        var raw = _fixturePath is null ? null : await File.ReadAllTextAsync(_fixturePath, cancellationToken);
        var limits = raw is null ? [] : UsageParser.Parse(raw);
        return new ProbeResult(UsageStatus.Ok, limits, SampleData.Account, RawJson: raw);
    }
}

internal static class SampleData
{
    /// <summary>Obviously fake account for fixtures and snapshots.</summary>
    public static readonly AccountInfo Account = new("Sample User", "user@example.com", "Example Org", "Pro");
}
