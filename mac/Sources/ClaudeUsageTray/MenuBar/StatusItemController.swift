import AppKit
import Combine
import UsageCore

/// The menu bar item: ring icon (+ optional percent), tooltip, left-click panel and right-click
/// menu (FR-05, FR-06, FR-07; docs/02-design.md §10.4).
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let viewModel: MainViewModel
    private let flyout: FlyoutController
    private let showMain: () -> Void
    private let quit: () -> Void
    private let menu = NSMenu()
    private let autoStartItem = NSMenuItem(title: "로그인 시 자동 실행", action: nil, keyEquivalent: "")
    private var subscription: AnyCancellable?
    private static let reopenGuard: TimeInterval = 0.35

    init(viewModel: MainViewModel, flyout: FlyoutController, showMain: @escaping () -> Void, quit: @escaping () -> Void) {
        self.viewModel = viewModel
        self.flyout = flyout
        self.showMain = showMain
        self.quit = quit
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            button.setAccessibilityLabel("Usage Tray")
        }
        buildMenu()

        subscription = viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.update() }
        update()
    }

    /// The native menu (FR-07): 사용량 창 열기 / 지금 새로고침 / 로그인 시 자동 실행 / 종료.
    private func buildMenu() {
        menu.autoenablesItems = false
        menu.delegate = self
        menu.addItem(item("사용량 창 열기", #selector(openMain)))
        menu.addItem(item("지금 새로고침", #selector(refreshNow)))
        menu.addItem(.separator())
        autoStartItem.target = self
        autoStartItem.action = #selector(toggleAutoStart)
        menu.addItem(autoStartItem)
        menu.addItem(.separator())
        menu.addItem(item("종료", #selector(quitApp)))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    func showFlyout() {
        viewModel.reapply() // refresh "Resets at …" texts relative to now
        flyout.show(below: buttonFrame(), buttonWindow: statusItem.button?.window)
    }

    private func buttonFrame() -> NSRect? {
        guard let button = statusItem.button, let window = button.window else { return nil }
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        return frame.width > 0 ? frame : nil
    }

    @objc private func clicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else if flyout.isShown {
            flyout.hide()
        } else if Date().timeIntervalSince(flyout.lastHiddenAt) > Self.reopenGuard {
            // If this same click already closed the panel, do not open it again straight away.
            showFlyout()
        }
    }

    /// Pops the menu up right below the item. The menu is never attached to the status item, so a
    /// plain click keeps opening the panel. (Attaching it for one click and calling performClick
    /// re-ran this action on macOS 27 instead of showing the menu, so a right-click opened the
    /// panel: U-02.)
    func showMenu() {
        flyout.hide()
        viewModel.refreshAutoStartFromSystem()
        autoStartItem.state = viewModel.autoStartEnabled ? .on : .off
        guard let button = statusItem.button else { return }
        let drop = Self.menuDrop(buttonBottom: button.window.map { $0.convertToScreen(button.convert(button.bounds, to: nil)).minY },
                                 visibleTop: (button.window?.screen ?? NSScreen.main)?.visibleFrame.maxY)
        let below = NSPoint(x: 0, y: button.isFlipped ? button.bounds.maxY + drop : -drop)
        menu.popUp(positioning: nil, at: below, in: button)
    }

    /// How far below the icon the menu's top edge goes: 4 pt, or more when that would still be
    /// inside the menu bar. A menu that starts inside the menu bar is not moved down by
    /// macOS 27.2 but scrolled, which hides its first item (U-07). Screen coordinates, y up.
    static func menuDrop(buttonBottom: CGFloat?, visibleTop: CGFloat?) -> CGFloat {
        guard let buttonBottom, let visibleTop else { return 4 }
        return max(4, buttonBottom - (visibleTop - 1))
    }

    func menuWillOpen(_ menu: NSMenu) { Log.info("Status menu shown (items=\(menu.items.count))") }
    func menuDidClose(_ menu: NSMenu) { Log.info("Status menu closed") }

    @objc private func openMain() { showMain() }
    @objc private func refreshNow() { viewModel.refresh() }
    @objc private func toggleAutoStart() { viewModel.setAutoStart(!viewModel.autoStartEnabled) }
    @objc private func quitApp() { quit() }

    private func update() {
        guard let button = statusItem.button else { return }
        let state = viewModel.state
        let session = viewModel.sessionLimit
        let dim = state.isStale || (state.status != .ok && state.status != .loading)

        button.image = StatusIconRenderer.image(percent: session?.percentPrecise, isCritical: session?.isCritical ?? false, isDim: dim)
        if viewModel.showPercentInMenuBar, let session {
            button.title = " \(session.percent)%"
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
        button.toolTip = viewModel.tooltip
    }

    func remove() {
        subscription = nil
        NSStatusBar.system.removeStatusItem(statusItem)
    }
}
