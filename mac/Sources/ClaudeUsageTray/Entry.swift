import AppKit
import UsageCore

/// Usage Tray for Claude Code, macOS version — entry point (docs/02-design.md §10).
@main
@MainActor
enum Entry {
    static func main() {
        let options = AppOptions.parse(Array(CommandLine.arguments.dropFirst()))
        Log.initialize()
        for error in options.errors { Log.warn("Argument: \(error)") }
        Log.info("Start v\(AppPaths.version) mode=\(options.mode) background=\(options.background) fixture=\(options.isFixtureMode)")

        // Verification hooks must not quietly ignore a mistyped argument and produce a wrong result.
        if options.mode != .normal, !options.errors.isEmpty {
            options.errors.forEach { print("argument error: \($0)") }
            exit(64)
        }

        switch options.mode {
        case .selfTest:
            Task { @MainActor in
                exit(await SelfTest.run(options))
            }
            dispatchMain()

        case .snapshot:
            _ = NSApplication.shared
            exit(SnapshotRenderer.run(options))

        case .uninstallCleanup:
            // Used by harness/scripts-mac/uninstall.sh: remove the login item before the app is deleted.
            do {
                guard AppPaths.isInstalledCopy else {
                    print("not an installed copy: login item left alone")
                    exit(1)
                }
                try LoginItemAutoStart().setEnabled(false)
                print("login item removed")
                exit(0)
            } catch {
                Log.error("Removing the login item failed", error)
                print("login item was not registered or could not be removed")
                exit(1)
            }

        case .normal:
            let application = NSApplication.shared
            let delegate = AppDelegate(options: options)
            application.delegate = delegate
            // Menu bar app: no Dock icon, no app switcher entry (also LSUIElement in Info.plist).
            application.setActivationPolicy(.accessory)
            application.run()
        }
    }
}
