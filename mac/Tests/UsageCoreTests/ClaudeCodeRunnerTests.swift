import Foundation
import Testing
@testable import UsageCore

/// Runs small fake `claude` scripts; the real CLI is only used when CUT_LIVE_CLI is set.
struct ClaudeCodeRunnerTests {
    private final class Lines: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [String] = []
        func add(_ line: String) { lock.lock(); lines.append(line); lock.unlock() }
        var all: [String] { lock.lock(); defer { lock.unlock() }; return lines }
    }

    private let dir = TestData.temporaryDirectory()
    private let log = Lines()

    private func script(_ body: String) throws -> String {
        let path = dir + "/claude"
        try Data("#!/bin/sh\n\(body)\n".utf8).write(to: URL(fileURLWithPath: path))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
        return path
    }

    private func runner(_ path: String?, maxWait: TimeInterval = 10) -> ClaudeCodeRunner {
        ClaudeCodeRunner(workingDirectory: dir + "/work", maxWait: maxWait, find: { path }, log: { [log] in log.add($0) })
    }

    private func waitForFile(_ path: String) async -> Bool {
        for _ in 0..<100 {
            if FileManager.default.fileExists(atPath: path) { return true }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return false
    }

    @Test func passesTheArgumentsAndLogsNoOutput() async throws {
        defer { try? FileManager.default.removeItem(atPath: dir) }
        let path = try script("printf '%s\\n' \"$@\" > args.txt; echo secret-output; echo secret-error >&2; exit 3")

        #expect(await runner(path).run() == .completed)

        let args = try String(contentsOfFile: dir + "/work/args.txt", encoding: .utf8).split(separator: "\n").map(String.init)
        #expect(args == ClaudeCodeCli.renewArguments)
        #expect(log.all.count == 1)
        #expect(log.all[0].hasPrefix("Claude Code run: Completed (exit=3, "))
    }

    @Test func missingAndBrokenCommands() async throws {
        defer { try? FileManager.default.removeItem(atPath: dir) }
        #expect(await runner(nil).run() == .notFound)
        #expect(await runner(dir + "/nothing-here").run() == .startFailed)
        #expect(log.all == ["Claude Code run: NotFound", "Claude Code run: StartFailed"])
    }

    @Test("ADR-014: a slow run is never killed and never started twice")
    func slowRunIsLeftAlone() async throws {
        defer { try? FileManager.default.removeItem(atPath: dir) }
        let path = try script("echo run >> runs.txt; sleep 2; touch done.txt")
        let runner = runner(path, maxWait: 0.3)

        #expect(await runner.run() == .stillRunning)
        #expect(await runner.run() == .stillRunning)
        #expect(await waitForFile(dir + "/work/done.txt"))
        #expect(try String(contentsOfFile: dir + "/work/runs.txt", encoding: .utf8) == "run\n")
    }

    @Test("real CLI: costs no usage, so safe to run by hand",
          .enabled(if: ProcessInfo.processInfo.environment["CUT_LIVE_CLI"] != nil))
    func realCommand() async {
        defer { try? FileManager.default.removeItem(atPath: dir) }
        #expect(await runner(ClaudeCodeCli.find(), maxWait: 60).run() == .completed)
        #expect(log.all.first?.hasPrefix("Claude Code run: Completed (exit=0, ") == true)
        print(log.all)
    }
}
