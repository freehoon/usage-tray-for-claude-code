using System.Diagnostics;
using System.Windows.Input;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Core.Usage;
using ClaudeUsageTray.Infrastructure;

namespace ClaudeUsageTray.ViewModels;

internal interface IUsageController
{
    Task RefreshNowAsync();
    void SetInterval(TimeSpan interval);
}

/// <summary>Shared by the main window ("확인창"), the flyout and the tray menu.</summary>
internal sealed class MainViewModel : ObservableObject
{
    public const string UsageWebPage = "https://claude.ai/settings/usage";

    private readonly IUsageController _controller;
    private readonly IAutoStart _autoStart;
    private readonly AppSettings _settings;
    private readonly Action<AppSettings> _saveSettings;
    private readonly TimeProvider _time;
    private readonly TimeZoneInfo _tz;

    private UsageState _state = UsageState.Initial(null);
    private bool _isRefreshing;
    private bool _autoStartEnabled;
    private string _accountName = "—";
    private string _accountEmail = "—";
    private string _accountOrg = "—";
    private string _accountPlan = "—";
    private bool _isLoggedIn;
    private string _loginStatusText = "확인 중";
    private string _lastCheckedText = "";

    public MainViewModel(IUsageController controller, IAutoStart autoStart, AppSettings settings,
        Action<AppSettings> saveSettings, TimeProvider? time = null, TimeZoneInfo? timeZone = null)
    {
        _controller = controller;
        _autoStart = autoStart;
        _settings = settings;
        _saveSettings = saveSettings;
        _time = time ?? TimeProvider.System;
        _tz = timeZone ?? TimeZoneInfo.Local;

        _autoStartEnabled = SafeIsAutoStartEnabled();
        RefreshCommand = new RelayCommand(() => _ = _controller.RefreshNowAsync(), () => !IsRefreshing);
        OpenWebCommand = new RelayCommand(OpenWeb);
    }

    public UsageCardViewModel Usage { get; } = new();
    public ICommand RefreshCommand { get; }
    public ICommand OpenWebCommand { get; }
    public UsageState State => _state;

    public string VersionText => $"v{AppPaths.Version}";

    public bool IsRefreshing
    {
        get => _isRefreshing;
        set
        {
            if (Set(ref _isRefreshing, value)) CommandManager.InvalidateRequerySuggested();
        }
    }

    public string AccountName { get => _accountName; private set => Set(ref _accountName, value); }
    public string AccountEmail { get => _accountEmail; private set => Set(ref _accountEmail, value); }
    public string AccountOrg { get => _accountOrg; private set => Set(ref _accountOrg, value); }
    public string AccountPlan { get => _accountPlan; private set => Set(ref _accountPlan, value); }
    public bool IsLoggedIn { get => _isLoggedIn; private set => Set(ref _isLoggedIn, value); }
    public string LoginStatusText { get => _loginStatusText; private set => Set(ref _loginStatusText, value); }
    public string LastCheckedText { get => _lastCheckedText; private set => Set(ref _lastCheckedText, value); }

    public bool AutoStartEnabled
    {
        get => _autoStartEnabled;
        set
        {
            if (_autoStartEnabled == value) return;
            try
            {
                _autoStart.SetEnabled(value);
                _autoStartEnabled = value;
            }
            catch (Exception ex)
            {
                Log.Error("Changing auto start failed", ex);
            }
            OnPropertyChanged();
        }
    }

    public int RefreshIntervalMinutes
    {
        get => _settings.RefreshIntervalMinutes;
        set
        {
            if (_settings.RefreshIntervalMinutes == value || !AppSettings.AllowedIntervals.Contains(value)) return;
            _settings.RefreshIntervalMinutes = value;
            _saveSettings(_settings);
            _controller.SetInterval(TimeSpan.FromMinutes(value));
            OnPropertyChanged();
        }
    }

    /// <summary>Tooltip for the tray icon (≤127 chars).</summary>
    public string TrayTooltip
    {
        get
        {
            var text = "Usage Tray";
            if (_state.Limits.Count > 0)
            {
                var parts = _state.Limits.Select(l => $"{ShortLabel(l)} {l.Percent}%");
                text += "\n" + string.Join(" · ", parts);
            }
            if (_state.Status is not (UsageStatus.Ok or UsageStatus.Loading))
                text += "\n" + (_state.IsStale ? "⚠ 오래된 데이터" : "⚠ " + _state.Status);
            return text.Length > 127 ? text[..127] : text;
        }
    }

    /// <summary>Session (5h) percent for the tray ring, or null if unknown.</summary>
    public UsageLimit? SessionLimit =>
        _state.Limits.FirstOrDefault(l => l.Kind == "session") ?? _state.Limits.FirstOrDefault();

    public void RefreshAutoStartFromSystem()
    {
        Set(ref _autoStartEnabled, SafeIsAutoStartEnabled(), nameof(AutoStartEnabled));
    }

    public void Apply(UsageState state)
    {
        _state = state;
        var now = _time.GetUtcNow();
        Usage.Apply(state, now, _tz);

        var account = state.Account;
        AccountName = Or(account?.DisplayName);
        AccountEmail = Or(account?.Email);
        AccountOrg = Or(account?.OrganizationName);
        AccountPlan = Or(account?.Plan);

        IsLoggedIn = state.Status is not (UsageStatus.NotLoggedIn) && account is not null;
        LoginStatusText = state.Status switch
        {
            UsageStatus.Loading => "확인 중",
            UsageStatus.NotLoggedIn => "로그인 필요",
            UsageStatus.TokenExpired => "토큰 만료",
            UsageStatus.Unauthorized => "인증 거부",
            _ => "로그인됨",
        };

        LastCheckedText = state.CheckedAt is { } checkedAt
            ? $"마지막 확인 {ResetTimeFormatter.FormatClock(checkedAt, _tz)}"
            : "아직 확인 전";

        OnPropertyChanged(nameof(State));
        OnPropertyChanged(nameof(TrayTooltip));
        OnPropertyChanged(nameof(SessionLimit));
    }

    /// <summary>Recompute time-relative texts ("Resets at …") without new data.</summary>
    public void Reapply() => Apply(_state);

    private static string ShortLabel(UsageLimit l) => l.Kind switch
    {
        "session" => "Session",
        "weekly_all" => "Weekly",
        _ => l.Label.EndsWith(" limit", StringComparison.Ordinal) ? l.Label[..^6] : l.Label,
    };

    private static string Or(string? value) => string.IsNullOrWhiteSpace(value) ? "—" : value;

    private bool SafeIsAutoStartEnabled()
    {
        try { return _autoStart.IsEnabled(); }
        catch (Exception ex) { Log.Warn($"Reading auto start failed: {ex.GetType().Name}"); return false; }
    }

    private static void OpenWeb()
    {
        try
        {
            Process.Start(new ProcessStartInfo(UsageWebPage) { UseShellExecute = true });
        }
        catch (Exception ex)
        {
            Log.Warn($"Opening browser failed: {ex.GetType().Name}");
        }
    }
}
