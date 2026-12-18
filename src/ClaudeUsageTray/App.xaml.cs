using System.Windows;
using System.Windows.Threading;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Diagnostics;
using ClaudeUsageTray.Infrastructure;
using ClaudeUsageTray.Services;
using ClaudeUsageTray.Tray;
using ClaudeUsageTray.ViewModels;
using ClaudeUsageTray.Views;

namespace ClaudeUsageTray;

public partial class App : Application
{
    private SingleInstance? _instance;
    private UsageMonitor? _monitor;
    private IUsageSource? _source;
    private TrayIconController? _tray;
    private MainViewModel? _vm;
    private MainWindow? _mainWindow;
    private FlyoutWindow? _flyout;
    private AppSettings _settings = new();
    private DispatcherTimer? _clockTimer;
    private bool _exiting;

    private sealed class MonitorController(Func<UsageMonitor?> monitor) : IUsageController
    {
        public Task RefreshNowAsync() => monitor()?.RefreshAsync(RefreshReason.Manual) ?? Task.CompletedTask;
        public void SetInterval(TimeSpan interval) => monitor()?.SetInterval(interval);
    }

    protected override async void OnStartup(StartupEventArgs e)
    {
        // ADR-007 (NFR-04): no Direct3D device. The GPU driver alone added ~150 MB private memory
        // the first time a window was shown; these small windows render fine in software.
        System.Windows.Media.RenderOptions.ProcessRenderMode = System.Windows.Interop.RenderMode.SoftwareOnly;
        base.OnStartup(e);
        Log.Init();
        DispatcherUnhandledException += OnDispatcherUnhandledException;
        AppDomain.CurrentDomain.UnhandledException += (_, args) =>
            Log.Error("Unhandled exception", args.ExceptionObject as Exception);

        var options = AppOptions.Parse(e.Args);
        foreach (var error in options.Errors) Log.Warn($"Argument: {error}");
        Log.Info($"Start v{AppPaths.Version} mode={options.Mode} background={options.Background} fixture={options.IsFixtureMode}");

        switch (options.Mode)
        {
            case AppMode.SelfTest:
                Shutdown(await SelfTest.RunAsync(options));
                return;
            case AppMode.Snapshot:
                Shutdown(RunSnapshot(options));
                return;
        }

        // FR-13: fixture runs use their own mutex so they can run next to the real instance.
        _instance = new SingleInstance(options.IsFixtureMode ? "ClaudeUsageTray.Fixture" : "ClaudeUsageTray");
        if (!_instance.TryAcquire())
        {
            Log.Info("Another instance is running");
            if (!options.Background) _instance.SignalFirstInstance();
            _instance.Dispose();
            _instance = null;
            Shutdown(0);
            return;
        }
        _instance.ShowRequested += () => Dispatcher.BeginInvoke(ShowMainWindow);

        StartTrayApp(options);
    }

    private void StartTrayApp(AppOptions options)
    {
        _settings = SettingsStore.Load();

        var autoStart = new RegistryAutoStart();
        if (!options.IsFixtureMode) autoStart.RepairIfBroken();

        UsageState? initial = null;
        UsageCache? cache = null;
        string? watchFile = null;

        if (options.IsFixtureMode)
        {
            var fixture = new FixtureUsageSource(options.FixturePath, options.Simulate);
            _source = fixture;
            // With --simulate, pre-load the fixture values so the error is shown over "stale" data.
            if (options.Simulate is { } s && s != UsageStatus.Ok && options.FixturePath is not null)
                initial = new UsageState(UsageStatus.Loading, fixture.LoadLimits(), fixture.PeekAccount(),
                    DateTimeOffset.Now.AddMinutes(-7), null);
        }
        else
        {
            var paths = ClaudePaths.Resolve();
            _source = new LiveUsageSource(paths);
            cache = new UsageCache(AppPaths.CacheFile);
            watchFile = paths.CredentialsFile;
        }

        _monitor = new UsageMonitor(_source, TimeSpan.FromMinutes(_settings.RefreshIntervalMinutes), cache, watchFile, initial);
        _vm = new MainViewModel(new MonitorController(() => _monitor), autoStart, _settings, SettingsStore.Save);

        _flyout = new FlyoutWindow { DataContext = _vm };
        _tray = new TrayIconController(_vm, _flyout, ShowMainWindow, () => _ = _monitor.RefreshAsync(RefreshReason.Manual), ExitApplication);
        _tray.FlyoutOpened += (_, _) => _monitor.NotifyFlyoutOpened();

        _monitor.StateChanged += (_, state) => _vm.Apply(state);
        _monitor.BusyChanged += (_, busy) => _vm.IsRefreshing = busy;

        // Keep "Resets at …" correct as the day changes even without new data.
        _clockTimer = new DispatcherTimer { Interval = TimeSpan.FromMinutes(1) };
        _clockTimer.Tick += (_, _) => _vm.Reapply();
        _clockTimer.Start();

        _monitor.Start();

        if (!options.Background) ShowMainWindow();
        if (options.ShowFlyout)
            Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, () => _tray.ShowFlyout());
    }

    private void ShowMainWindow()
    {
        if (_exiting || _vm is null) return;

        if (_mainWindow is null)
        {
            _mainWindow = new MainWindow { DataContext = _vm };
            _mainWindow.HiddenToTray += (_, _) =>
            {
                if (_settings.TrayHintShown) return;
                _settings.TrayHintShown = true;
                SettingsStore.Save(_settings);
                _tray?.ShowBalloon("Usage Tray","트레이에서 계속 실행됩니다. 아이콘을 클릭하면 사용량이 보입니다.");
            };
        }

        _vm.RefreshAutoStartFromSystem();
        _vm.Reapply();
        _mainWindow.BringToFront();
    }

    private void ExitApplication()
    {
        if (_exiting) return;
        _exiting = true;
        Log.Info("Exit requested");

        _clockTimer?.Stop();
        if (_mainWindow is not null)
        {
            _mainWindow.AllowClose = true;
            _mainWindow.Close();
        }
        _flyout?.Close();
        _tray?.Dispose();
        _monitor?.Dispose();
        (_source as IDisposable)?.Dispose();
        _instance?.Dispose();
        _instance = null;
        Shutdown(0);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        // Covers logoff/shutdown, where ExitApplication isn't called.
        _tray?.Dispose();
        _monitor?.Dispose();
        _instance?.Dispose();
        base.OnExit(e);
    }

    private static int RunSnapshot(AppOptions options)
    {
        try
        {
            return SnapshotRenderer.Run(options);
        }
        catch (Exception ex)
        {
            Log.Error("Snapshot failed", ex);
            return 10;
        }
    }

    private void OnDispatcherUnhandledException(object sender, DispatcherUnhandledExceptionEventArgs e)
    {
        Log.Error("Unhandled UI exception", e.Exception);
        e.Handled = true; // stay alive in the tray; the error is in the log
    }
}
