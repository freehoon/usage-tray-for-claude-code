import AppKit
import Combine
import SwiftUI

private final class FlyoutPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// The usage panel under the menu bar icon (FR-06, docs/02-design.md §10.5).
/// Opens with a short fade + slide down from the menu bar; closes on an outside click, Esc or
/// a second click on the icon. It stays glued to its top edge when the content changes height.
@MainActor
final class FlyoutController {
    private static let gapBelowMenuBar: CGFloat = 6
    private static let screenMargin: CGFloat = 8
    private static let slide: CGFloat = 10

    private let panel: FlyoutPanel
    private let hosting: NSHostingView<FlyoutView>
    private var anchor: NSRect?
    /// The menu bar item's own window: clicks there are handled by the item's action, not here.
    private weak var anchorWindow: NSWindow?
    /// When the panel last started hiding; the menu bar item ignores a click that arrives right after.
    private(set) var lastHiddenAt = Date.distantPast
    private var monitors: [Any] = []
    private var subscription: AnyCancellable?
    private var hiding = false

    /// Raised after the panel opened (the monitor refreshes stale data).
    var onOpened: (() -> Void)?

    init(viewModel: MainViewModel, onOpenMain: @escaping () -> Void) {
        panel = FlyoutPanel(contentRect: NSRect(x: 0, y: 0, width: Theme.cardWidth, height: 200),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: FlyoutView(viewModel: viewModel))
        hosting.sizingOptions = [.intrinsicContentSize]

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentView = hosting

        hosting.rootView = FlyoutView(viewModel: viewModel, onOpenMain: { [weak self] in
            self?.hide()
            onOpenMain()
        })

        // Content can change size while open (loading → data, error text): keep the top edge fixed.
        subscription = viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.relayout() }
    }

    var isShown: Bool { panel.isVisible && !hiding }

    /// - Parameters:
    ///   - buttonFrame: the menu bar item in screen coordinates, if known.
    ///   - buttonWindow: the window that hosts the menu bar item.
    func show(below buttonFrame: NSRect?, buttonWindow: NSWindow? = nil) {
        hiding = false
        anchor = buttonFrame ?? Self.fallbackAnchor()
        anchorWindow = buttonWindow

        let target = targetFrame()
        panel.alphaValue = 0
        panel.setFrame(target.offsetBy(dx: 0, dy: Self.slide), display: true)
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.invalidateShadow()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 1
        }
        installMonitors()

        let visible = (screen()?.visibleFrame).map { NSStringFromRect($0) } ?? "-"
        Log.info("Flyout shown frame=\(NSStringFromRect(target)) anchor=\(NSStringFromRect(anchor ?? .zero)) visibleFrame=\(visible)")
        onOpened?()
    }

    func hide() {
        guard panel.isVisible, !hiding else { return }
        hiding = true
        lastHiddenAt = Date()
        removeMonitors()

        let start = panel.frame
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(start.offsetBy(dx: 0, dy: Self.slide * 0.6), display: true)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self, self.hiding else { return } // re-opened during the animation
                self.panel.orderOut(nil)
                self.hiding = false
            }
        })
    }

    private func relayout() {
        guard panel.isVisible, !hiding else { return }
        let target = targetFrame()
        if target != panel.frame {
            panel.setFrame(target, display: true)
            panel.invalidateShadow()
        }
    }

    /// Centred under the icon, kept inside the screen, just below the menu bar.
    private func targetFrame() -> NSRect {
        let size = hosting.fittingSize
        let anchor = self.anchor ?? Self.fallbackAnchor()
        let visible = screen()?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var x = anchor.midX - size.width / 2
        x = min(x, visible.maxX - size.width - Self.screenMargin)
        x = max(x, visible.minX + Self.screenMargin)
        let top = min(anchor.minY, visible.maxY) - Self.gapBelowMenuBar
        return NSRect(x: x.rounded(), y: (top - size.height).rounded(), width: size.width, height: size.height)
    }

    private func screen() -> NSScreen? {
        guard let anchor else { return NSScreen.main }
        return NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
    }

    /// Top-right corner of the main screen, used when the menu bar item has no window yet.
    private static func fallbackAnchor() -> NSRect {
        let frame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let visible = NSScreen.main?.visibleFrame ?? frame
        return NSRect(x: frame.maxX - 60, y: visible.maxY, width: 24, height: frame.maxY - visible.maxY)
    }

    private func installMonitors() {
        removeMonitors()
        // Clicks in other apps (or on the desktop) close the panel.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown], handler: { [weak self] _ in
            self?.hide()
        }) {
            monitors.append(global)
        }
        // Esc, and clicks on this app's other windows. Clicks on the menu bar item toggle through its own action.
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown], handler: { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { // Esc
                    self.hide()
                    return nil
                }
                return event
            }
            if let window = event.window, window !== self.panel, window !== self.anchorWindow {
                self.hide()
            }
            return event
        }) {
            monitors.append(local)
        }
    }

    private func removeMonitors() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    func close() {
        removeMonitors()
        subscription = nil
        panel.orderOut(nil)
    }
}
