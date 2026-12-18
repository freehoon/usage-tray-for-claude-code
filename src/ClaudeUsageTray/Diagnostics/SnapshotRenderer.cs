using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Core.Usage;
using ClaudeUsageTray.Infrastructure;
using ClaudeUsageTray.Services;
using ClaudeUsageTray.ViewModels;
using ClaudeUsageTray.Views;

namespace ClaudeUsageTray.Diagnostics;

/// <summary>
/// --snapshot (ADR-006): renders the card, flyout or main window to PNG without showing a window,
/// from fixture data and a fixed clock, so the verifier can compare against the reference image.
/// </summary>
internal static class SnapshotRenderer
{
    private sealed class NullController : IUsageController
    {
        public Task RefreshNowAsync() => Task.CompletedTask;
        public void SetInterval(TimeSpan interval) { }
    }

    private sealed class FixedTime(DateTimeOffset now, TimeZoneInfo zone) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now.ToUniversalTime();
        public override TimeZoneInfo LocalTimeZone => zone;
    }

    public static int Run(AppOptions options)
    {
        if (options.SnapshotPath is null)
        {
            Log.Error("--snapshot requires an output path");
            return 2;
        }

        if (options.SnapshotTarget == "traymenu")
        {
            RenderTrayMenu(options.SnapshotPath);
            Log.Info($"Snapshot written: traymenu → {options.SnapshotPath}");
            return 0;
        }

        var tz = options.TimeZone ?? TimeZoneInfo.Local;
        var now = options.Now ?? DateTimeOffset.Now;

        IReadOnlyList<UsageLimit> limits = options.FixturePath is null
            ? []
            : UsageParser.Parse(File.ReadAllText(options.FixturePath));

        var status = options.Simulate ?? UsageStatus.Ok;
        var account = status == UsageStatus.NotLoggedIn ? null : SampleData.Account;
        var state = new UsageState(status, limits, account, now.AddMinutes(-1), now,
            RetryAfter: status == UsageStatus.RateLimited ? TimeSpan.FromMinutes(2) : null);

        var vm = new MainViewModel(new NullController(), new FakeAutoStart(true), new AppSettings(), _ => { },
            new FixedTime(now, tz), tz);
        vm.Apply(state);

        FrameworkElement element = options.SnapshotTarget switch
        {
            "flyout" => Prepare(new FlyoutWindow().DetachContentForSnapshot(), vm, background: null),
            "main" => Prepare(new MainWindow().DetachContentForSnapshot(), vm, (Brush)Application.Current.Resources["WindowBrush"]),
            _ => Prepare(new Border
            {
                Width = 284,
                Padding = new Thickness(16, 13, 16, 0),
                Child = new UsageCard(),
            }, vm.Usage, (Brush)Application.Current.Resources["PanelBrush"]),
        };

        Render(element, options.SnapshotPath, options.Scale);
        Log.Info($"Snapshot written: {options.SnapshotTarget} → {options.SnapshotPath}");
        return 0;
    }

    /// <summary>
    /// The tray menu with "지금 새로고침" highlighted and auto-start checked (TC-23, design §5.5).
    /// Drawn off-screen through the real renderer; the menu is never shown.
    /// </summary>
    private static void RenderTrayMenu(string path)
    {
        using var menu = Tray.TrayIconController.BuildMenu(() => { }, () => { }, () => { }, () => { }, out var autoStart);
        autoStart.Checked = true;
        menu.CreateControl();
        menu.PerformLayout();
        menu.Items[1].Select();

        using var bitmap = new System.Drawing.Bitmap(menu.Width, menu.Height);
        menu.DrawToBitmap(bitmap, new System.Drawing.Rectangle(0, 0, menu.Width, menu.Height));
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        bitmap.Save(path, System.Drawing.Imaging.ImageFormat.Png);
    }

    private static FrameworkElement Prepare(FrameworkElement element, object dataContext, Brush? background)
    {
        element.DataContext = dataContext;
        // Always wrap: a root element's ActualWidth excludes its own Margin (the flyout's shadow room).
        return new Border { Background = background ?? Brushes.Transparent, Child = element };
    }

    private static void Render(FrameworkElement element, string path, double scale)
    {
        element.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        element.Arrange(new Rect(element.DesiredSize));
        element.UpdateLayout();

        var width = (int)Math.Ceiling(element.ActualWidth * scale);
        var height = (int)Math.Ceiling(element.ActualHeight * scale);
        var bitmap = new RenderTargetBitmap(width, height, 96 * scale, 96 * scale, PixelFormats.Pbgra32);
        bitmap.Render(element);

        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(bitmap));
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using var stream = File.Create(path);
        encoder.Save(stream);
    }
}
