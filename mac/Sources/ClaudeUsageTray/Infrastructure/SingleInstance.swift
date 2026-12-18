import Foundation

/// FR-13: one instance per user. A second launch asks the first one to show its main window and
/// exits. (Opening the .app from Finder is already single-instance; this covers direct launches.)
final class SingleInstance: NSObject {
    private let lockPath: String
    private let notificationName: Notification.Name
    private var descriptor: Int32 = -1
    private var onShow: (() -> Void)?

    init(name: String) {
        lockPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("\(name).lock")
        notificationName = Notification.Name("\(AppPaths.bundleIdentifier).\(name).show")
    }

    /// Holds an advisory lock for the life of the process; the kernel drops it if we crash.
    func tryAcquire() -> Bool {
        descriptor = open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        if descriptor < 0 { return true } // cannot lock: do not block the app
        if flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            close(descriptor)
            descriptor = -1
            return false
        }
        return true
    }

    func listenForShowRequests(_ handler: @escaping () -> Void) {
        onShow = handler
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(showRequested), name: notificationName, object: nil,
            suspensionBehavior: .deliverImmediately)
    }

    func signalFirstInstance() {
        DistributedNotificationCenter.default().postNotificationName(
            notificationName, object: nil, userInfo: nil, deliverImmediately: true)
    }

    @objc private func showRequested() {
        DispatchQueue.main.async { [weak self] in self?.onShow?() }
    }

    func release() {
        DistributedNotificationCenter.default().removeObserver(self)
        if descriptor >= 0 {
            flock(descriptor, LOCK_UN)
            close(descriptor)
            descriptor = -1
        }
    }
}
