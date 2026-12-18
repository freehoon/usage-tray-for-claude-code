import CryptoKit
import Foundation

/// Where Claude Code keeps its data on macOS. Everything here is read-only for this app (ADR-002).
public struct ClaudePaths: Equatable, Sendable {
    public static let configDirEnvVar = "CLAUDE_CONFIG_DIR"
    public static let defaultKeychainService = "Claude Code-credentials"

    public let configDir: String
    /// Plain-file fallback Claude Code uses when the keychain is unavailable.
    public let credentialsFile: String
    public let globalConfigFile: String
    /// Generic-password service name of the login keychain item that holds the OAuth login.
    public let keychainService: String

    public init(configDir: String, credentialsFile: String, globalConfigFile: String,
                keychainService: String = ClaudePaths.defaultKeychainService) {
        self.configDir = configDir
        self.credentialsFile = credentialsFile
        self.globalConfigFile = globalConfigFile
        self.keychainService = keychainService
    }

    /// - Parameters:
    ///   - getEnv: injectable for tests; defaults to the process environment.
    ///   - home: injectable for tests; defaults to the user's home directory.
    public static func resolve(getEnv: ((String) -> String?)? = nil, home: String? = nil) -> ClaudePaths {
        let env = getEnv ?? { ProcessInfo.processInfo.environment[$0] }
        let homeDir = home ?? NSHomeDirectory()

        if let custom = env(configDirEnvVar)?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            let dir = (custom as NSString).expandingTildeInPath
            return ClaudePaths(
                configDir: dir,
                credentialsFile: (dir as NSString).appendingPathComponent(".credentials.json"),
                globalConfigFile: (dir as NSString).appendingPathComponent(".claude.json"),
                keychainService: keychainService(forCustomConfigDir: dir))
        }

        let configDir = (homeDir as NSString).appendingPathComponent(".claude")
        return ClaudePaths(
            configDir: configDir,
            credentialsFile: (configDir as NSString).appendingPathComponent(".credentials.json"),
            globalConfigFile: (homeDir as NSString).appendingPathComponent(".claude.json"))
    }

    /// With CLAUDE_CONFIG_DIR set, Claude Code adds the first 8 hex digits of SHA-256(config dir)
    /// to the service name. Not verified on a real machine yet (see docs/WORKLOG.md).
    static func keychainService(forCustomConfigDir dir: String) -> String {
        let digest = SHA256.hash(data: Data(dir.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "\(defaultKeychainService)-\(hex.prefix(8))"
    }
}
