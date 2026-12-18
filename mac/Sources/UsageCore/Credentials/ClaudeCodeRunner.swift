import Foundation

/// Runs the Claude Code CLI in the background so that it renews its own login (docs/02-design.md §10.9).
/// The process is never killed, not even on timeout or when this app exits: stopping it between
/// receiving a new token and saving it would sign the user out of Claude Code.
public final class ClaudeCodeRunner: @unchecked Sendable {
    private let workingDirectory: String
    private let maxWait: TimeInterval
    private let find: @Sendable () -> String?
    private let log: @Sendable (String) -> Void

    private let lock = NSLock()
    private var process: Process?

    /// - Parameter log: gets result names, exit codes and durations only — never the CLI's output.
    public init(workingDirectory: String, maxWait: TimeInterval = 60,
                find: @escaping @Sendable () -> String? = { ClaudeCodeCli.find() },
                log: @escaping @Sendable (String) -> Void = { _ in }) {
        self.workingDirectory = workingDirectory
        self.maxWait = maxWait
        self.find = find
        self.log = log
    }

    public func run() async -> CliRunResult {
        let started = Date()
        let once = Once()
        let result: CliRunResult = await withCheckedContinuation { continuation in
            let finish: @Sendable (CliRunResult) -> Void = { result in
                if once.claim() { continuation.resume(returning: result) }
            }
            if let failure = start(onExit: { [log] exitCode in
                let seconds = String(format: "%.1f", Date().timeIntervalSince(started))
                log("Claude Code run: Completed (exit=\(exitCode), \(seconds) s)")
                finish(.completed)
            }) {
                finish(failure)
                return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + maxWait) { finish(.stillRunning) }
        }
        switch result {
        case .completed: break // logged when the process ended, however late that was
        case .stillRunning: log("Claude Code run: StillRunning after \(Int(Date().timeIntervalSince(started))) s")
        case .notFound, .startFailed: log("Claude Code run: \(result.rawValue)")
        }
        return result
    }

    /// nil when the process was started; otherwise why it wasn't.
    private func start(onExit: @escaping @Sendable (Int32) -> Void) -> CliRunResult? {
        lock.lock()
        defer { lock.unlock() }
        if let process, process.isRunning { return .stillRunning }
        process = nil
        guard let executable = find() else { return .notFound }

        try? FileManager.default.createDirectory(atPath: workingDirectory, withIntermediateDirectories: true)
        let child = Process()
        child.executableURL = URL(fileURLWithPath: executable)
        child.arguments = ClaudeCodeCli.renewArguments
        child.environment = ClaudeCodeCli.environment(for: executable, base: ProcessInfo.processInfo.environment)
        child.currentDirectoryURL = URL(fileURLWithPath: workingDirectory, isDirectory: true)
        // No pipes: the output holds account details and isn't needed, and a pipe would break
        // under the child if this app quits first.
        child.standardInput = FileHandle.nullDevice
        child.standardOutput = FileHandle.nullDevice
        child.standardError = FileHandle.nullDevice
        child.terminationHandler = { onExit($0.terminationStatus) }
        do {
            try child.run()
        } catch {
            return .startFailed
        }
        process = child
        return nil
    }

    /// Lets exactly one of "process ended" and "waited long enough" answer.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var claimed = false

        func claim() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if claimed { return false }
            claimed = true
            return true
        }
    }
}
