import AppKit
import UsageCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let options: AppOptions
    private var instance: SingleInstance?
    private var monitor: UsageMonitor?
    private var viewModel: MainViewModel?
    private var statusController: StatusItemController?
    private var flyout: FlyoutController?
    private var mainWindow: MainWindowController?
    private var clockTimer: Timer?
    private var launchedAtLogin = false
    private var exiting = false

    init(options: AppOptions) {
        self.options = options
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        let byEvent = LoginLaunch.isLoginItemLaunch()
        let loginAt = LoginSession.consoleLoginTime()
        let bySession = LoginSession.isSoonAfterLogin(start: Date(), loginAt: loginAt)
        launchedAtLogin = byEvent || bySession
        let sinceLogin = loginAt.map { String(format: "%.0fs", Date().timeIntervalSince($0)) } ?? "-"
        Log.info("Login launch check (event=\(byEvent), sinceLogin=\(sinceLogin), session=\(bySession))")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // FR-13: fixture runs use their own lock so they can run next to the real instance.
        let instance = SingleInstance(name: options.isFixtureMode ? "ClaudeUsageTray.Fixture" : "ClaudeUsageTray")
        guard instance.tryAcquire() else {
            Log.info("Another instance is running")
            if !options.background { instance.signalFirstInstance() }
            exit(0)
        }
        instance.listenForShowRequests { [weak self] in self?.showMainWindow() }
        self.instance = instance

        buildMainMenu()
        startMenuBarApp()
    }

    private func startMenuBarApp() {
        var settings = SettingsStore.load()
        let autoStart: AutoStart = options.isFixtureMode ? FakeAutoStart(false) : SystemAutoStart.make()

        // ADR-011: like the Windows installer's pre-ticked option, an installed copy turns on
        // "open at login" once, on its first run. macOS shows its own notice; the user can switch it off.
        if !options.isFixtureMode, !settings.autoStartInitialized, AppPaths.isInstalledCopy {
            do {
                try autoStart.setEnabled(true)
            } catch {
                Log.error("Initial auto start registration failed", error)
            }
            settings.autoStartInitialized = true
            SettingsStore.save(settings)
        }

        let source: UsageSource
        var initial: UsageState?
        var cache: UsageCache?
        if options.isFixtureMode {
            let fixture = FixtureUsageSource(fixturePath: options.fixturePath, simulate: options.simulate)
            source = fixture
            // With --simulate, pre-load the fixture values so the error is shown over "stale" data.
            if let simulate = options.simulate, simulate != .ok, options.fixturePath != nil {
                initial = UsageState(status: .loading, limits: fixture.loadLimits(), account: fixture.peekAccount(),
                                     dataFetchedAt: Date().addingTimeInterval(-7 * 60), checkedAt: nil)
            }
        } else {
            source = LiveUsageSource(paths: ClaudePaths.resolve())
            cache = UsageCache(path: AppPaths.cacheFile)
        }

        let monitor = UsageMonitor(source: source, interval: TimeInterval(settings.refreshIntervalMinutes * 60), cache: cache,
                                   watchCredentials: !options.isFixtureMode, initial: initial)
        let viewModel = MainViewModel(autoStart: autoStart, settings: settings, saveSettings: SettingsStore.save)
        viewModel.onRefresh = { [weak monitor] in
            Task { await monitor?.refresh(.manual) }
        }
        viewModel.onIntervalChanged = { [weak monitor] minutes in
            monitor?.setInterval(TimeInterval(minutes * 60))
        }

        let flyout = FlyoutController(viewModel: viewModel, onOpenMain: { [weak self] in self?.showMainWindow() })
        flyout.onOpened = { [weak monitor] in monitor?.notifyFlyoutOpened() }
        let statusController = StatusItemController(viewModel: viewModel, flyout: flyout,
                                                    showMain: { [weak self] in self?.showMainWindow() },
                                                    quit: { [weak self] in self?.exitApplication() })

        monitor.onStateChanged = { [weak viewModel] state in viewModel?.apply(state) }
        monitor.onBusyChanged = { [weak viewModel] busy in viewModel?.isRefreshing = busy }

        self.monitor = monitor
        self.viewModel = viewModel
        self.flyout = flyout
        self.statusController = statusController

        // Keep "Resets at …" correct as the day changes even without new data.
        let clock = Timer(timeInterval: 60, target: self, selector: #selector(clockTick), userInfo: nil, repeats: true)
        clock.tolerance = 10
        RunLoop.main.add(clock, forMode: .common)
        clockTimer = clock

        monitor.start()

        let quiet = options.background || launchedAtLogin
        Log.info("Menu bar app started (quiet=\(quiet), loginItem=\(launchedAtLogin), installed=\(AppPaths.isInstalledCopy))")
        if !quiet { showMainWindow() }
        if options.showFlyout {
            // Give the menu bar item a moment to get its place.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.statusController?.showFlyout()
            }
        }
        if options.showMenu {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.statusController?.showMenu()
            }
        }
    }

    /// An accessory app shows no menu bar of its own, but the key equivalents still work while
    /// the main window is key: ⌘W closes (hides) it, ⌘R refreshes, ⌘Q quits.
    private func buildMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Usage Tray for Claude Code 종료", action: #selector(quitFromMenu), keyEquivalent: "q").target = self
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "파일")
        fileMenu.addItem(withTitle: "지금 새로고침", action: #selector(refreshFromMenu), keyEquivalent: "r").target = self
        fileMenu.addItem(withTitle: "창 닫기", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        NSApp.mainMenu = main
    }

    @objc private func quitFromMenu() { exitApplication() }
    @objc private func refreshFromMenu() { viewModel?.refresh() }
    @objc private func clockTick() { viewModel?.reapply() }

    private func showMainWindow() {
        guard !exiting, let viewModel else { return }
        if mainWindow == nil { mainWindow = MainWindowController(viewModel: viewModel) }
        viewModel.refreshAutoStartFromSystem()
        viewModel.reapply()
        mainWindow?.bringToFront()
    }

    /// Opening the app again (Finder, Spotlight, Launchpad) brings the main window to the front.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func exitApplication() {
        if exiting { return }
        Log.info("Exit requested")
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        exiting = true
        clockTimer?.invalidate()
        mainWindow?.close()
        flyout?.close()
        statusController?.remove()
        monitor?.stop()
        instance?.release()
        Log.info("Exited")
    }
}
