import AppKit
import Combine
import SwiftUI

/// Hosts `MainView` in a normal window. Closing it only hides it; the app stays in the menu bar.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let hosting: NSHostingView<MainView>
    private var subscription: AnyCancellable?

    init(viewModel: MainViewModel) {
        hosting = NSHostingView(rootView: MainView(viewModel: viewModel))
        hosting.sizingOptions = [.intrinsicContentSize]
        let size = hosting.fittingSize
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: true)
        super.init()

        window.title = "Usage Tray for Claude Code"
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(srgbRed: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255, alpha: 1)
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = hosting
        window.center()

        // The error text can add or remove lines: follow the content height, top edge fixed.
        subscription = viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.fitToContent() }
    }

    var isVisible: Bool { window.isVisible }

    func bringToFront() {
        fitToContent()
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        Log.info("Main window shown frame=\(NSStringFromRect(window.frame))")
    }

    private func fitToContent() {
        let size = hosting.fittingSize
        let current = window.contentRect(forFrameRect: window.frame)
        guard abs(current.height - size.height) > 0.5 || abs(current.width - size.width) > 0.5 else { return }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        window.setFrame(frame, display: true)
    }

    // Close (red button, ⌘W) hides the window; the app keeps running in the menu bar (FR-08).
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        window.orderOut(nil)
        Log.info("Main window hidden to the menu bar")
        return false
    }

    func close() {
        subscription = nil
        window.delegate = nil
        window.orderOut(nil)
    }
}
