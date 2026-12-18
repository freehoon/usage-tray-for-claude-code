import AppKit
import ServiceManagement

protocol AutoStart {
    func isEnabled() -> Bool
    func setEnabled(_ enabled: Bool) throws
    /// For the self-test report.
    var statusText: String { get }
}

/// "Open at Login" through the system login-items list (ADR-011). The user can also see and
/// switch it in System Settings › General › Login Items.
struct LoginItemAutoStart: AutoStart {
    func isEnabled() -> Bool { SMAppService.mainApp.status == .enabled }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
        } else {
            try SMAppService.mainApp.unregister()
        }
        Log.info("AutoStart set to \(enabled) (status \(statusText))")
    }

    var statusText: String {
        switch SMAppService.mainApp.status {
        case .enabled: return "enabled"
        case .notRegistered: return "notRegistered"
        case .requiresApproval: return "requiresApproval"
        case .notFound: return "notFound"
        @unknown default: return "unknown"
        }
    }
}

/// A copy outside the Applications folders (a development build) must not talk to the login-items
/// service at all: it has the same bundle identifier as the installed copy, and even reading
/// `SMAppService.mainApp.status` makes macOS point the login item at whichever copy asked (U-06).
struct UnavailableAutoStart: AutoStart {
    func isEnabled() -> Bool { false }
    func setEnabled(_ enabled: Bool) throws {
        Log.info("AutoStart not changed: only an installed copy has a login item")
    }
    var statusText: String { "notInstalledCopy" }
}

enum SystemAutoStart {
    static func make() -> AutoStart {
        AppPaths.isInstalledCopy ? LoginItemAutoStart() : UnavailableAutoStart()
    }
}

/// Snapshots and fixture runs: no system change.
final class FakeAutoStart: AutoStart {
    private var enabled: Bool

    init(_ enabled: Bool) { self.enabled = enabled }

    func isEnabled() -> Bool { enabled }
    func setEnabled(_ enabled: Bool) throws { self.enabled = enabled }
    var statusText: String { enabled ? "enabled (fake)" : "notRegistered (fake)" }
}

enum LoginLaunch {
    /// True when macOS started the app as a login item (so it should stay in the menu bar
    /// without opening the main window). Must be asked during application launch.
    static func isLoginItemLaunch() -> Bool {
        let openApplication: AEEventID = 0x6F61_7070    // 'oapp'
        let propData: AEKeyword = 0x7072_6474           // 'prdt'
        let launchedAsLogInItem: OSType = 0x6C67_6974   // 'lgit'

        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == openApplication else { return false }
        return event.paramDescriptor(forKeyword: propData)?.enumCodeValue == launchedAsLogInItem
    }
}
