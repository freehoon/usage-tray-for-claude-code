import Foundation

/// Where the Claude Code CLI lives and how it is asked to renew its own login (FR-17, ADR-014).
public enum ClaudeCodeCli {
    /// "/usage" makes no model call, so it costs no usage. The budget cap only matters for a
    /// version that doesn't know the command and would send it as a prompt.
    public static let renewArguments = [
        "-p", "/usage",
        "--safe-mode",
        "--no-session-persistence",
        "--strict-mcp-config",
        "--max-budget-usd", "0.01",
    ]

    /// Removed from the child's environment: with these set it would not use (or renew) the stored login.
    public static let ignoredEnvVars = [
        "ANTHROPIC_API_KEY",
        "ANTHROPIC_AUTH_TOKEN",
        "ANTHROPIC_BASE_URL",
        "CLAUDE_CODE_OAUTH_TOKEN",
    ]

    private static let systemBins = ["/opt/homebrew/bin", "/usr/local/bin"]

    /// Full path of the `claude` command, or nil when the CLI isn't installed.
    /// An app started at login doesn't get the shell's PATH, so the known install folders come first.
    public static func find(getEnv: ((String) -> String?)? = nil, home: String? = nil,
                            isExecutable: ((String) -> Bool)? = nil) -> String? {
        let env = getEnv ?? { ProcessInfo.processInfo.environment[$0] }
        let homeDir = home ?? NSHomeDirectory()
        let check = isExecutable ?? { path in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && !isDirectory.boolValue
                && FileManager.default.isExecutableFile(atPath: path)
        }

        let pathFolders = (env("PATH") ?? "").split(separator: ":").map(String.init).filter { $0.hasPrefix("/") }
        let folders = [homeDir + "/.local/bin", homeDir + "/.claude/local"] + systemBins + pathFolders
        return folders
            .filter { !isInsideAppBundle($0) }
            .map { ($0 as NSString).appendingPathComponent("claude") }
            .first(where: check)
    }

    /// The desktop app's executable is "Claude"; file names ignore case here, and starting it would open a window.
    private static func isInsideAppBundle(_ folder: String) -> Bool {
        folder.split(separator: "/").contains { $0.lowercased().hasSuffix(".app") }
    }

    /// The child's environment. Older npm installs are scripts that need `node`, so its usual folders are added.
    static func environment(for executable: String, base: [String: String]) -> [String: String] {
        var env = base
        for name in ignoredEnvVars { env[name] = nil }
        var folders: [String] = []
        let inherited = (base["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":").map(String.init)
        for folder in [(executable as NSString).deletingLastPathComponent] + systemBins + inherited where !folders.contains(folder) {
            folders.append(folder)
        }
        env["PATH"] = folders.joined(separator: ":")
        return env
    }
}
