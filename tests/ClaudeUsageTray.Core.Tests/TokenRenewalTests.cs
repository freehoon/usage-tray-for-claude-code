using System.Net;
using ClaudeUsageTray.Core.Credentials;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core.Tests;

/// <summary>FR-17, ADR-014: an expired login is renewed by running Claude Code.</summary>
public sealed class TokenRenewalTests : IDisposable
{
    private sealed class Clock(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class CountingHandler(string body) : HttpMessageHandler
    {
        public List<string?> Tokens { get; } = [];

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Tokens.Add(request.Headers.Authorization?.Parameter);
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(body) });
        }
    }

    private readonly string _dir = Directory.CreateTempSubdirectory("cut-").FullName;
    private readonly Clock _clock = new(TestData.Now);
    private readonly CountingHandler _handler = new(TestData.Fixture("usage-live-2026-12-03.json"));
    private int _runs;

    public void Dispose() => Directory.Delete(_dir, recursive: true);

    private void WriteLogin(string token, TimeSpan expiresIn) =>
        File.WriteAllText(Path.Combine(_dir, ".credentials.json"),
            $$$"""{"claudeAiOauth":{"accessToken":"{{{token}}}","expiresAt":{{{(_clock.Now + expiresIn).ToUnixTimeMilliseconds()}}},"subscriptionType":"max"}}""");

    private UsageProbe Probe(Func<CliRunResult> run)
    {
        var paths = ClaudePaths.Resolve(name => name == ClaudePaths.ConfigDirEnvVar ? _dir : null);
        var renewer = new TokenRenewer(_ => { _runs++; return Task.FromResult(run()); }, _clock);
        return new UsageProbe(paths, new UsageApiClient(new HttpClient(_handler)), _clock, renewer);
    }

    [Fact]
    public async Task Expired_login_is_renewed_and_fetched_in_the_same_pass()
    {
        WriteLogin("old", TimeSpan.FromHours(-7));
        var probe = Probe(() => { WriteLogin("new", TimeSpan.FromHours(8)); return CliRunResult.Completed; });

        var result = await probe.RunAsync(CancellationToken.None);

        Assert.Equal(UsageStatus.Ok, result.Status);
        Assert.Equal(3, result.Limits.Count);
        Assert.Equal("renewal=Renewed", result.Detail);
        Assert.Equal(["new"], _handler.Tokens); // the expired token is never sent
        Assert.Equal(1, _runs);
    }

    [Fact]
    public async Task Valid_login_never_starts_claude_code()
    {
        WriteLogin("valid", TimeSpan.FromHours(1));

        var result = await Probe(() => CliRunResult.Completed).RunAsync(CancellationToken.None, userRequested: true);

        Assert.Equal(UsageStatus.Ok, result.Status);
        Assert.Null(result.Detail);
        Assert.Equal(0, _runs);
    }

    [Fact]
    public async Task Missing_login_never_starts_claude_code()
    {
        var result = await Probe(() => CliRunResult.Completed).RunAsync(CancellationToken.None);

        Assert.Equal(UsageStatus.NotLoggedIn, result.Status);
        Assert.Equal(0, _runs);
    }

    [Theory]
    [InlineData(CliRunResult.Completed, "NotRenewed")]
    [InlineData(CliRunResult.NotFound, "CliNotFound")]
    [InlineData(CliRunResult.StartFailed, "StartFailed")]
    [InlineData(CliRunResult.StillRunning, "StillRunning")]
    public async Task Failed_renewal_stays_expired_and_does_not_call_the_api(CliRunResult run, string outcome)
    {
        WriteLogin("old", TimeSpan.FromHours(-7));

        var result = await Probe(() => run).RunAsync(CancellationToken.None);

        Assert.Equal(UsageStatus.TokenExpired, result.Status);
        Assert.EndsWith($", renewal={outcome}", result.Detail);
        Assert.Empty(_handler.Tokens);
    }

    [Fact]
    public async Task Login_removed_during_the_run_is_reported_as_not_logged_in()
    {
        WriteLogin("old", TimeSpan.FromHours(-7));
        var probe = Probe(() => { File.WriteAllText(Path.Combine(_dir, ".credentials.json"), "{}"); return CliRunResult.Completed; });

        Assert.Equal(UsageStatus.NotLoggedIn, (await probe.RunAsync(CancellationToken.None)).Status);
        Assert.Empty(_handler.Tokens);
    }

    [Fact]
    public async Task Retries_wait_2_4_8_16_30_minutes()
    {
        WriteLogin("old", TimeSpan.FromHours(-7));
        var probe = Probe(() => CliRunResult.Completed);
        await probe.RunAsync(CancellationToken.None);

        var expectedRuns = 1;
        foreach (var minutes in new[] { 2, 4, 8, 16, 30, 30 })
        {
            _clock.Now += TimeSpan.FromMinutes(minutes) - TimeSpan.FromSeconds(1);
            var waiting = await probe.RunAsync(CancellationToken.None);
            Assert.EndsWith("renewal=Waiting", waiting.Detail);
            Assert.Equal(expectedRuns, _runs);

            _clock.Now += TimeSpan.FromSeconds(1);
            await probe.RunAsync(CancellationToken.None);
            Assert.Equal(++expectedRuns, _runs);
        }
    }

    [Fact]
    public async Task Manual_refresh_skips_the_wait_and_success_resets_it()
    {
        WriteLogin("old", TimeSpan.FromHours(-7));
        var succeed = false;
        var probe = Probe(() =>
        {
            if (succeed) WriteLogin("new", TimeSpan.FromHours(8));
            return CliRunResult.Completed;
        });
        await probe.RunAsync(CancellationToken.None);
        await probe.RunAsync(CancellationToken.None, userRequested: true);
        Assert.Equal(2, _runs);

        succeed = true;
        Assert.Equal(UsageStatus.Ok, (await probe.RunAsync(CancellationToken.None, userRequested: true)).Status);

        // The next expiry is handled at once, not after the earlier delay.
        _clock.Now += TimeSpan.FromHours(8);
        Assert.Equal(UsageStatus.Ok, (await probe.RunAsync(CancellationToken.None)).Status);
        Assert.Equal(4, _runs);
    }

    private static string? Find(string? path, params string[] existing) => ClaudeCodeCli.Find(
        name => name switch
        {
            "USERPROFILE" => @"C:\Users\someone",
            "APPDATA" => @"C:\Users\someone\AppData\Roaming",
            "PATH" => path,
            _ => null,
        },
        file => existing.Contains(file, StringComparer.OrdinalIgnoreCase));

    private const string Native = @"C:\Users\someone\.local\bin\claude.exe";
    private const string Npm = @"C:\Users\someone\AppData\Roaming\npm\node_modules\@anthropic-ai\claude-code\bin\claude.exe";
    private const string Desktop = @"C:\Users\someone\AppData\Local\AnthropicClaude\claude.exe";

    [Fact]
    public void Finds_native_then_npm_then_path()
    {
        Assert.Equal(Native, Find(@"D:\tools", Native, Npm, @"D:\tools\claude.exe"));
        Assert.Equal(Npm, Find(@"D:\tools", Npm, @"D:\tools\claude.exe"));
        Assert.Equal(@"D:\tools\claude.exe", Find(@"C:\Windows; ""D:\tools"" ;", @"D:\tools\claude.exe"));
        Assert.Null(Find(null));
    }

    [Fact] // the desktop app has the same file name; starting it would open a window
    public void Never_picks_the_desktop_app_or_a_relative_folder()
    {
        Assert.Null(Find(@"C:\Users\someone\AppData\Local\AnthropicClaude", Desktop));
        Assert.Null(Find(@"C:\Users\someone\AppData\Local\Microsoft\WindowsApps", @"C:\Users\someone\AppData\Local\Microsoft\WindowsApps\claude.exe"));
        Assert.Null(Find(@".;bin", @".\claude.exe", @"bin\claude.exe"));
    }
}
