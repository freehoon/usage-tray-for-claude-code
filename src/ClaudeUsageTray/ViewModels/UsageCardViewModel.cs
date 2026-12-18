using System.Collections.ObjectModel;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Core.Usage;

namespace ClaudeUsageTray.ViewModels;

internal sealed class LimitItemViewModel : ObservableObject
{
    private string _label = "";
    private string _percentText = "";
    private double _barValue;
    private string _resetText = "";
    private bool _isCritical;

    public string Kind { get; init; } = "";
    public string Label { get => _label; set => Set(ref _label, value); }
    public string PercentText { get => _percentText; set => Set(ref _percentText, value); }
    public double BarValue { get => _barValue; set => Set(ref _barValue, value); }
    public string ResetText { get => _resetText; set => Set(ref _resetText, value); }
    public bool IsCritical { get => _isCritical; set => Set(ref _isCritical, value); }

    public void Update(UsageLimit limit, DateTimeOffset now, TimeZoneInfo tz)
    {
        Label = limit.Label;
        PercentText = $"{limit.Percent}%";
        BarValue = Math.Clamp(limit.PercentPrecise, 0, 100);
        ResetText = ResetTimeFormatter.Format(limit.ResetsAt, now, tz);
        IsCritical = limit.IsCritical;
    }
}

/// <summary>Backs <c>UsageCard</c> (shared by the main window and the flyout).</summary>
internal sealed class UsageCardViewModel : ObservableObject
{
    private string? _statusMessage;
    private bool _isStale;
    private string _lastUpdatedText = "";
    private bool _isEmpty = true;

    public ObservableCollection<LimitItemViewModel> Limits { get; } = [];

    public string? StatusMessage
    {
        get => _statusMessage;
        private set
        {
            if (Set(ref _statusMessage, value)) OnPropertyChanged(nameof(HasStatusMessage));
        }
    }

    public bool HasStatusMessage => !string.IsNullOrEmpty(_statusMessage);
    public bool IsStale { get => _isStale; private set => Set(ref _isStale, value); }
    public bool IsEmpty { get => _isEmpty; private set => Set(ref _isEmpty, value); }

    /// <summary>"Updated 4:57 PM" (time of the data shown).</summary>
    public string LastUpdatedText { get => _lastUpdatedText; private set => Set(ref _lastUpdatedText, value); }

    public void Apply(UsageState state, DateTimeOffset now, TimeZoneInfo tz)
    {
        // Update rows in place when the set of limits is unchanged (no flicker), otherwise rebuild.
        var same = Limits.Count == state.Limits.Count
            && Limits.Select(l => l.Kind + "|" + l.Label).SequenceEqual(state.Limits.Select(l => l.Kind + "|" + l.Label));
        if (!same)
        {
            Limits.Clear();
            foreach (var limit in state.Limits) Limits.Add(new LimitItemViewModel { Kind = limit.Kind });
        }
        for (var i = 0; i < state.Limits.Count; i++) Limits[i].Update(state.Limits[i], now, tz);

        IsEmpty = Limits.Count == 0;
        IsStale = state.IsStale;

        var message = StatusText.For(state.Status, state.RetryAfter);
        if (state.Status == UsageStatus.Ok && state.Limits.Count == 0)
            message = "표시할 사용량 한도 정보가 없습니다.";
        if (state.IsStale && message is not null && state.DataFetchedAt is { } fetched)
            message += $" (표시 값: {ResetTimeFormatter.FormatClock(fetched, tz)} 기준)";
        StatusMessage = message;

        LastUpdatedText = state.DataFetchedAt is { } at
            ? $"Updated {ResetTimeFormatter.FormatClock(at, tz)}"
            : "Not updated yet";
    }
}
