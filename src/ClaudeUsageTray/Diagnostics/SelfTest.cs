using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Core.Account;
using ClaudeUsageTray.Core.Usage;
using ClaudeUsageTray.Infrastructure;
using ClaudeUsageTray.Services;

namespace ClaudeUsageTray.Diagnostics;

/// <summary>
/// --selftest (ADR-006): one real probe without UI, written as JSON for the verifier.
/// The report never contains the token; the e-mail is masked.
/// </summary>
internal static class SelfTest
{
    public static async Task<int> RunAsync(AppOptions options)
    {
        var outPath = options.OutPath ?? Path.Combine(AppPaths.LocalDir, "selftest.json");
        try
        {
            var paths = ClaudePaths.Resolve();
            using var http = Http.Create();
            var probe = new UsageProbe(paths, new UsageApiClient(http, userAgent: Http.UserAgent));
            var result = await probe.RunAsync(CancellationToken.None);

            var now = DateTimeOffset.Now;
            var tz = options.TimeZone ?? TimeZoneInfo.Local;
            var exitCode = ExitCodeFor(result.Status);
            var creds = result.Credentials?.Credentials;
            var autoStart = new RegistryAutoStart();

            var report = new
            {
                ok = result.Status == UsageStatus.Ok,
                exitCode,
                status = result.Status.ToString(),
                detail = result.Detail,
                version = AppPaths.Version,
                checkedAt = now.ToString("o"),
                timeZone = tz.Id,
                paths = new
                {
                    configDir = paths.ConfigDir,
                    credentialsFile = paths.CredentialsFile,
                    credentialsExists = File.Exists(paths.CredentialsFile),
                    globalConfigFile = paths.GlobalConfigFile,
                    globalConfigExists = File.Exists(paths.GlobalConfigFile),
                },
                credentials = new
                {
                    status = result.Credentials?.Status.ToString(),
                    tokenPresent = creds is not null,
                    expiresAt = creds?.ExpiresAt?.ToString("o"),
                    expired = creds?.IsExpired(now),
                    subscriptionType = creds?.SubscriptionType,
                    rateLimitTier = creds?.RateLimitTier,
                },
                account = result.Account is null ? null : new
                {
                    displayName = result.Account.DisplayName,
                    emailMasked = AccountInfo.MaskEmail(result.Account.Email),
                    organizationName = AccountInfo.MaskEmailsIn(result.Account.OrganizationName),
                    plan = result.Account.Plan,
                },
                api = new
                {
                    endpoint = UsageApiClient.DefaultEndpoint,
                    httpStatus = result.HttpStatus,
                    durationMs = result.Duration is { } d ? (int)d.TotalMilliseconds : (int?)null,
                    retryAfterSeconds = result.RetryAfter is { } r ? (int)r.TotalSeconds : (int?)null,
                },
                limits = result.Limits.Select(l => new
                {
                    kind = l.Kind,
                    label = l.Label,
                    percent = l.Percent,
                    percentPrecise = l.PercentPrecise,
                    severity = l.Severity,
                    resetsAt = l.ResetsAt?.ToString("o"),
                    resetText = ResetTimeFormatter.Format(l.ResetsAt, now, tz),
                }),
                autoStart = new
                {
                    enabled = autoStart.IsEnabled(),
                    command = RegistryAutoStart.GetCommand(),
                },
            };

            Write(outPath, report);
            Log.Info($"Self-test finished: {result.Status} (exit {exitCode})");
            return exitCode;
        }
        catch (Exception ex)
        {
            Log.Error("Self-test crashed", ex);
            Write(outPath, new { ok = false, exitCode = 10, status = "Exception", detail = ex.GetType().Name + ": " + ex.Message });
            return 10;
        }
    }

    internal static int ExitCodeFor(UsageStatus status) => status switch
    {
        UsageStatus.Ok => 0,
        UsageStatus.NotLoggedIn => 2,
        UsageStatus.TokenExpired => 3,
        UsageStatus.Unauthorized or UsageStatus.Forbidden => 4,
        UsageStatus.RateLimited => 5,
        UsageStatus.NetworkError => 6,
        UsageStatus.ApiError => 7,
        UsageStatus.ParseError => 8,
        _ => 9,
    };

    private static void Write(string path, object report)
    {
        var json = JsonSerializer.Serialize(report, new JsonSerializerOptions
        {
            WriteIndented = true,
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        });
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path, json, new UTF8Encoding(false));
    }
}
