using System.Net;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.Core.Tests;

public class ApiAndProbeTests
{
    private sealed class StubHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public HttpRequestMessage? LastRequest { get; private set; }

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            LastRequest = request;
            return Task.FromResult(respond(request));
        }
    }

    private static (UsageApiClient Client, StubHandler Handler) Client(HttpStatusCode code, string body = "{}", Action<HttpResponseMessage>? configure = null)
    {
        var handler = new StubHandler(_ =>
        {
            var response = new HttpResponseMessage(code) { Content = new StringContent(body) };
            configure?.Invoke(response);
            return response;
        });
        return (new UsageApiClient(new HttpClient(handler)), handler);
    }

    [Fact] // design §3.1: required headers
    public async Task Sends_bearer_token_and_beta_header()
    {
        var (client, handler) = Client(HttpStatusCode.OK, TestData.Fixture("usage-live-2026-12-03.json"));

        var result = await client.FetchAsync("fake-token", CancellationToken.None);

        Assert.Equal(FetchStatus.Ok, result.Status);
        Assert.Equal(3, result.Limits.Count);
        var request = handler.LastRequest!;
        Assert.Equal(UsageApiClient.DefaultEndpoint, request.RequestUri!.ToString());
        Assert.Equal("Bearer", request.Headers.Authorization!.Scheme);
        Assert.Equal("fake-token", request.Headers.Authorization.Parameter);
        Assert.Equal(UsageApiClient.BetaHeaderValue, request.Headers.GetValues("anthropic-beta").Single());
    }

    [Theory] // FR-12
    [InlineData(HttpStatusCode.Unauthorized, FetchStatus.Unauthorized)]
    [InlineData(HttpStatusCode.Forbidden, FetchStatus.Forbidden)]
    [InlineData(HttpStatusCode.InternalServerError, FetchStatus.HttpError)]
    [InlineData(HttpStatusCode.BadGateway, FetchStatus.HttpError)]
    public async Task Maps_http_errors(HttpStatusCode code, FetchStatus expected)
    {
        var (client, _) = Client(code);
        Assert.Equal(expected, (await client.FetchAsync("t", CancellationToken.None)).Status);
    }

    [Fact] // NFR-02
    public async Task Rate_limit_reads_retry_after()
    {
        var (client, _) = Client(HttpStatusCode.TooManyRequests, configure: r =>
            r.Headers.RetryAfter = new System.Net.Http.Headers.RetryConditionHeaderValue(TimeSpan.FromSeconds(90)));

        var result = await client.FetchAsync("t", CancellationToken.None);

        Assert.Equal(FetchStatus.RateLimited, result.Status);
        Assert.Equal(TimeSpan.FromSeconds(90), result.RetryAfter);
    }

    [Fact]
    public async Task Html_body_is_a_parse_error_not_a_crash()
    {
        var (client, _) = Client(HttpStatusCode.OK, "<html>maintenance</html>");
        Assert.Equal(FetchStatus.ParseError, (await client.FetchAsync("t", CancellationToken.None)).Status);
    }

    [Fact]
    public async Task Network_failure_is_reported()
    {
        var handler = new StubHandler(_ => throw new HttpRequestException("no route"));
        var client = new UsageApiClient(new HttpClient(handler));
        Assert.Equal(FetchStatus.NetworkError, (await client.FetchAsync("t", CancellationToken.None)).Status);
    }

    [Fact] // ADR-002: no credentials → no network call at all
    public async Task Probe_without_credentials_does_not_call_the_api()
    {
        var calls = 0;
        var handler = new StubHandler(_ => { calls++; return new HttpResponseMessage(HttpStatusCode.OK); });
        var dir = Path.Combine(Path.GetTempPath(), "cut-" + Guid.NewGuid());
        var paths = new ClaudePaths(dir, Path.Combine(dir, ".credentials.json"), Path.Combine(dir, ".claude.json"));

        var result = await new UsageProbe(paths, new UsageApiClient(new HttpClient(handler))).RunAsync(CancellationToken.None);

        Assert.Equal(UsageStatus.NotLoggedIn, result.Status);
        Assert.Equal(0, calls);
    }

    [Fact] // ADR-002: expired token → no network call, TokenExpired
    public async Task Probe_with_expired_token_does_not_call_the_api()
    {
        var calls = 0;
        var handler = new StubHandler(_ => { calls++; return new HttpResponseMessage(HttpStatusCode.OK); });
        var dir = Directory.CreateTempSubdirectory("cut-").FullName;
        try
        {
            var expired = DateTimeOffset.UtcNow.AddHours(-1).ToUnixTimeMilliseconds();
            File.WriteAllText(Path.Combine(dir, ".credentials.json"),
                $$$"""{"claudeAiOauth":{"accessToken":"fake","expiresAt":{{{expired}}},"subscriptionType":"max","rateLimitTier":"default_claude_max_20x"}}""");
            File.Copy(TestData.FixturePath("claude-global.json"), Path.Combine(dir, ".claude.json"));
            var paths = ClaudePaths.Resolve(name => name == ClaudePaths.ConfigDirEnvVar ? dir : null);

            var result = await new UsageProbe(paths, new UsageApiClient(new HttpClient(handler))).RunAsync(CancellationToken.None);

            Assert.Equal(UsageStatus.TokenExpired, result.Status);
            Assert.Equal(0, calls);
            Assert.Equal("Max 20x", result.Account!.Plan);
            Assert.Equal("Sample User", result.Account.DisplayName);
        }
        finally
        {
            Directory.Delete(dir, recursive: true);
        }
    }

    [Fact]
    public void Paths_default_and_override()
    {
        var defaults = ClaudePaths.Resolve(_ => null, @"C:\Users\someone");
        Assert.Equal(@"C:\Users\someone\.claude\.credentials.json", defaults.CredentialsFile);
        Assert.Equal(@"C:\Users\someone\.claude.json", defaults.GlobalConfigFile);

        var custom = ClaudePaths.Resolve(_ => @"D:\cc", @"C:\Users\someone");
        Assert.Equal(@"D:\cc\.credentials.json", custom.CredentialsFile);
        Assert.Equal(@"D:\cc\.claude.json", custom.GlobalConfigFile);
    }

    [Theory]
    [InlineData(UsageStatus.TokenExpired)]
    [InlineData(UsageStatus.NotLoggedIn)]
    [InlineData(UsageStatus.ParseError)]
    public void Every_error_status_has_a_message(UsageStatus status) =>
        Assert.False(string.IsNullOrWhiteSpace(StatusText.For(status)));

    [Fact]
    public void Stale_flag_only_when_old_values_are_shown_after_a_failure()
    {
        var limit = new UsageLimit("session", "Session (5hr)", 10, 10, null, "normal");
        Assert.False(new UsageState(UsageStatus.Ok, [limit], null, null, null).IsStale);
        Assert.True(new UsageState(UsageStatus.NetworkError, [limit], null, null, null).IsStale);
        Assert.False(new UsageState(UsageStatus.NetworkError, [], null, null, null).IsStale);
    }
}
