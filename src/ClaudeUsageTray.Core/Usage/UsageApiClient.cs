using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace ClaudeUsageTray.Core.Usage;

public enum FetchStatus
{
    Ok,
    Unauthorized,
    Forbidden,
    RateLimited,
    HttpError,
    NetworkError,
    Timeout,
    ParseError,
}

public sealed record UsageFetchResult(
    FetchStatus Status,
    IReadOnlyList<UsageLimit> Limits,
    string? RawJson = null,
    int? HttpStatus = null,
    TimeSpan? RetryAfter = null,
    string? Error = null);

/// <summary>Client for the (undocumented) Claude OAuth usage endpoint. See docs/02-design.md §3.1.</summary>
public sealed class UsageApiClient
{
    public const string DefaultEndpoint = "https://api.anthropic.com/api/oauth/usage";
    public const string BetaHeaderValue = "oauth-2025-04-20";

    private readonly HttpClient _http;
    private readonly Uri _endpoint;
    private readonly string _userAgent;
    private readonly TimeProvider _time;

    public UsageApiClient(HttpClient http, string? endpoint = null, string? userAgent = null, TimeProvider? time = null)
    {
        _http = http;
        _endpoint = new Uri(endpoint ?? DefaultEndpoint);
        _userAgent = userAgent ?? "ClaudeUsageTray/1.0";
        _time = time ?? TimeProvider.System;
    }

    public async Task<UsageFetchResult> FetchAsync(string accessToken, CancellationToken cancellationToken)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, _endpoint);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        request.Headers.TryAddWithoutValidation("anthropic-beta", BetaHeaderValue);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.TryAddWithoutValidation("User-Agent", _userAgent);

        HttpResponseMessage response;
        try
        {
            response = await _http.SendAsync(request, HttpCompletionOption.ResponseContentRead, cancellationToken);
        }
        catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            return new(FetchStatus.Timeout, [], Error: "Request timed out");
        }
        catch (HttpRequestException ex)
        {
            return new(FetchStatus.NetworkError, [], Error: ex.HttpRequestError.ToString());
        }

        using (response)
        {
            var code = (int)response.StatusCode;
            switch (response.StatusCode)
            {
                case HttpStatusCode.Unauthorized:
                    return new(FetchStatus.Unauthorized, [], HttpStatus: code);
                case HttpStatusCode.Forbidden:
                    return new(FetchStatus.Forbidden, [], HttpStatus: code);
                case HttpStatusCode.TooManyRequests:
                    return new(FetchStatus.RateLimited, [], HttpStatus: code, RetryAfter: GetRetryAfter(response));
            }

            if (!response.IsSuccessStatusCode)
                return new(FetchStatus.HttpError, [], HttpStatus: code, Error: $"HTTP {code}");

            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            try
            {
                var limits = UsageParser.Parse(body);
                return new(FetchStatus.Ok, limits, body, code);
            }
            catch (Exception ex) when (ex is JsonException or UsageFormatException)
            {
                return new(FetchStatus.ParseError, [], HttpStatus: code, Error: ex.GetType().Name);
            }
        }
    }

    private TimeSpan? GetRetryAfter(HttpResponseMessage response)
    {
        var header = response.Headers.RetryAfter;
        if (header?.Delta is { } delta) return delta;
        if (header?.Date is { } date)
        {
            var wait = date - _time.GetUtcNow();
            return wait > TimeSpan.Zero ? wait : TimeSpan.Zero;
        }
        return null;
    }
}
