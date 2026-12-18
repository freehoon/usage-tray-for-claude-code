using System.Windows.Threading;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Infrastructure;
using Microsoft.Win32;

namespace ClaudeUsageTray.Services;

internal enum RefreshReason
{
    Startup,
    Scheduled,
    Manual,
    FlyoutOpened,
    CredentialsChanged,
    Resumed,
}

/// <summary>
/// Schedules probes and turns their results into <see cref="UsageState"/> (docs/02-design.md §4).
/// Lives on the UI thread; only the HTTP call itself is awaited.
/// </summary>
internal sealed class UsageMonitor : IDisposable
{
    private static readonly TimeSpan MinManualGap = TimeSpan.FromSeconds(10);
    private static readonly TimeSpan FlyoutStaleAfter = TimeSpan.FromMinutes(1);
    private static readonly TimeSpan MaxBackoff = TimeSpan.FromMinutes(30);

    private readonly IUsageSource _source;
    private readonly UsageCache? _cache;
    private readonly string? _watchFile;
    private readonly TimeProvider _time;
    private readonly DispatcherTimer _timer;
    private readonly DispatcherTimer _debounce;
    private readonly CancellationTokenSource _cts = new();

    private FileSystemWatcher? _watcher;
    private UsageState _state;
    private DateTimeOffset? _lastAttempt;
    private DateTimeOffset _rateLimitedUntil = DateTimeOffset.MinValue;
    private int _rateLimitHits;
    private bool _busy;
    private bool _disposed;

    public UsageMonitor(IUsageSource source, TimeSpan interval, UsageCache? cache, string? watchFile, UsageState? initial = null, TimeProvider? time = null)
    {
        _source = source;
        _cache = cache;
        _watchFile = watchFile;
        _time = time ?? TimeProvider.System;
        _state = initial ?? UsageState.Initial(null);

        _timer = new DispatcherTimer(DispatcherPriority.Background) { Interval = interval };
        _timer.Tick += async (_, _) => await RefreshAsync(RefreshReason.Scheduled);

        _debounce = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
        _debounce.Tick += async (_, _) =>
        {
            _debounce.Stop();
            if (_state.Status is UsageStatus.NotLoggedIn or UsageStatus.TokenExpired or UsageStatus.Unauthorized)
                await RefreshAsync(RefreshReason.CredentialsChanged);
        };
    }

    public event EventHandler<UsageState>? StateChanged;
    public event EventHandler<bool>? BusyChanged;

    public UsageState State => _state;
    public bool IsBusy => _busy;
    public TimeSpan Interval => _timer.Interval;

    public void Start()
    {
        // Show cached values straight away (NFR-06), then fetch.
        if (_state.Limits.Count == 0 && _cache?.Load() is { } cached)
            _state = _state with { Limits = cached.Limits, DataFetchedAt = cached.FetchedAt };
        if (_state.Account is null)
            _state = _state with { Account = SafePeekAccount() };
        StateChanged?.Invoke(this, _state);

        _timer.Start();
        StartWatcher();
        SystemEvents.PowerModeChanged += OnPowerModeChanged;
        _ = RefreshAsync(RefreshReason.Startup);
    }

    public void SetInterval(TimeSpan interval)
    {
        _timer.Stop();
        _timer.Interval = interval;
        _timer.Start();
        Log.Info($"Refresh interval set to {interval.TotalMinutes} min");
    }

    public void NotifyFlyoutOpened()
    {
        var now = _time.GetUtcNow();
        if (_state.CheckedAt is null || now - _state.CheckedAt.Value > FlyoutStaleAfter)
            _ = RefreshAsync(RefreshReason.FlyoutOpened);
    }

    public async Task RefreshAsync(RefreshReason reason)
    {
        if (_busy || _disposed) return;

        var now = _time.GetUtcNow();
        if (now < _rateLimitedUntil)
        {
            Log.Info($"Refresh ({reason}) skipped: rate limited until {_rateLimitedUntil:HH:mm:ss}");
            return;
        }
        if (reason == RefreshReason.Manual && _lastAttempt is { } last && now - last < MinManualGap)
            return;

        SetBusy(true);
        _lastAttempt = now;
        try
        {
            var result = await _source.FetchAsync(reason == RefreshReason.Manual, _cts.Token);
            Apply(result);
        }
        catch (OperationCanceledException) when (_cts.IsCancellationRequested)
        {
            // shutting down
        }
        catch (Exception ex)
        {
            Log.Error($"Refresh ({reason}) failed", ex);
            Apply(new ProbeResult(UsageStatus.ApiError, [], null, Detail: ex.GetType().Name));
        }
        finally
        {
            SetBusy(false);
        }
    }

    private void Apply(ProbeResult result)
    {
        if (_disposed) return;
        var now = _time.GetUtcNow();

        if (result.Status == UsageStatus.Ok)
        {
            _rateLimitHits = 0;
            _rateLimitedUntil = DateTimeOffset.MinValue;
            _state = new UsageState(UsageStatus.Ok, result.Limits, result.Account ?? _state.Account, now, now);
            if (result.RawJson is not null) _cache?.Save(result.RawJson, now);
        }
        else
        {
            TimeSpan? retryAfter = null;
            if (result.Status == UsageStatus.RateLimited)
            {
                _rateLimitHits++;
                retryAfter = result.RetryAfter ?? Backoff(_rateLimitHits);
                _rateLimitedUntil = now + retryAfter.Value;
            }

            var account = result.Status == UsageStatus.NotLoggedIn ? result.Account : result.Account ?? _state.Account;
            _state = _state with
            {
                Status = result.Status,
                Account = account,
                CheckedAt = now,
                RetryAfter = retryAfter,
                Detail = result.Detail,
            };
        }

        Log.Info($"Usage state: {_state.Status} (limits={_state.Limits.Count}, http={result.HttpStatus?.ToString() ?? "-"}, detail={result.Detail ?? "-"})");
        StateChanged?.Invoke(this, _state);
    }

    internal static TimeSpan Backoff(int hits)
    {
        var minutes = Math.Pow(2, Math.Clamp(hits, 1, 6)); // 2,4,8,16,32 → capped
        var span = TimeSpan.FromMinutes(minutes);
        return span > MaxBackoff ? MaxBackoff : span;
    }

    private Core.Account.AccountInfo? SafePeekAccount()
    {
        try { return _source.PeekAccount(); }
        catch (Exception ex) { Log.Warn($"PeekAccount failed: {ex.GetType().Name}"); return null; }
    }

    private void SetBusy(bool busy)
    {
        _busy = busy;
        BusyChanged?.Invoke(this, busy);
    }

    private void StartWatcher()
    {
        if (_watchFile is null) return;
        var dir = Path.GetDirectoryName(_watchFile);
        if (dir is null || !Directory.Exists(dir)) return;

        try
        {
            _watcher = new FileSystemWatcher(dir, Path.GetFileName(_watchFile))
            {
                NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName | NotifyFilters.Size | NotifyFilters.CreationTime,
                EnableRaisingEvents = true,
            };
            FileSystemEventHandler onChange = (_, _) => _timer.Dispatcher.BeginInvoke(RestartDebounce);
            _watcher.Changed += onChange;
            _watcher.Created += onChange;
            _watcher.Renamed += (_, _) => _timer.Dispatcher.BeginInvoke(RestartDebounce);
        }
        catch (Exception ex)
        {
            Log.Warn($"Credentials watcher unavailable: {ex.GetType().Name}");
        }
    }

    private void RestartDebounce()
    {
        if (_disposed) return;
        _debounce.Stop();
        _debounce.Start();
    }

    private void OnPowerModeChanged(object? sender, PowerModeChangedEventArgs e)
    {
        if (e.Mode != PowerModes.Resume) return;
        _timer.Dispatcher.BeginInvoke(async () =>
        {
            await Task.Delay(TimeSpan.FromSeconds(5));
            await RefreshAsync(RefreshReason.Resumed);
        });
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        SystemEvents.PowerModeChanged -= OnPowerModeChanged;
        _timer.Stop();
        _debounce.Stop();
        _cts.Cancel();
        _watcher?.Dispose();
        _cts.Dispose();
    }
}
