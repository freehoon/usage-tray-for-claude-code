import Foundation
import Security

public enum CredentialStatus: String, Sendable {
    case ok = "Ok"
    case notFound = "NotFound"
    case noOAuthEntry = "NoOAuthEntry"
    case unreadable = "Unreadable"
}

public struct CredentialReadResult: Sendable, CustomStringConvertible {
    public let status: CredentialStatus
    public let credentials: OAuthCredentials?
    /// Diagnostic text. Never contains keychain or file content.
    public let error: String?
    /// "keychain" or "file".
    public var source: String?

    public init(status: CredentialStatus, credentials: OAuthCredentials? = nil, error: String? = nil, source: String? = nil) {
        self.status = status
        self.credentials = credentials
        self.error = error
        self.source = source
    }

    public var description: String {
        "CredentialReadResult(\(status.rawValue), \(credentials?.description ?? "nil"), \(error ?? "nil"))"
    }
}

/// A place the Claude Code login can be read from. Implementations never write.
public protocol CredentialStore: Sendable {
    func read() -> CredentialReadResult
    /// When the stored login last changed, without reading the secret. nil if unknown or missing.
    func modificationDate() -> Date?
}

public enum CredentialParser {
    public static func parse(_ data: Data) -> CredentialReadResult {
        let root: Any
        do {
            root = try Json.parse(data)
        } catch {
            // No parser message here: it could quote the content.
            return CredentialReadResult(status: .unreadable, error: "Invalid JSON")
        }

        guard let oauth = (root as? JsonObject)?.obj("claudeAiOauth"),
              let token = oauth.str("accessToken"),
              !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return CredentialReadResult(status: .noOAuthEntry)
        }

        let expiresAt = oauth.long("expiresAt").map { Date(timeIntervalSince1970: Double($0) / 1000.0) }
        return CredentialReadResult(status: .ok, credentials: OAuthCredentials(
            accessToken: token,
            expiresAt: expiresAt,
            subscriptionType: oauth.str("subscriptionType"),
            rateLimitTier: oauth.str("rateLimitTier")))
    }
}

/// `.credentials.json` (the fallback Claude Code uses when it cannot use the keychain).
public struct FileCredentialStore: CredentialStore {
    public let path: String

    public init(path: String) { self.path = path }

    public func read() -> CredentialReadResult {
        guard FileManager.default.fileExists(atPath: path) else {
            return CredentialReadResult(status: .notFound, source: "file")
        }
        guard let data = SharedFile.read(path) else {
            return CredentialReadResult(status: .unreadable, error: "Read failed", source: "file")
        }
        var result = CredentialParser.parse(data)
        result.source = "file"
        return result
    }

    public func modificationDate() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}

/// The login keychain item Claude Code maintains (ADR-010).
/// The secret is read through `/usr/bin/security`, which Claude Code itself uses to write the
/// item, so macOS does not ask the user for permission. Attributes are read in-process.
public struct KeychainCredentialStore: CredentialStore {
    public let service: String
    public let timeout: TimeInterval

    public init(service: String = ClaudePaths.defaultKeychainService, timeout: TimeInterval = 15) {
        self.service = service
        self.timeout = timeout
    }

    public func read() -> CredentialReadResult {
        switch SecurityTool.findGenericPassword(service: service, timeout: timeout) {
        case .found(let data):
            var result = CredentialParser.parse(data)
            result.source = "keychain"
            return result
        case .notFound:
            return CredentialReadResult(status: .notFound, source: "keychain")
        case .failed(let reason):
            return CredentialReadResult(status: .unreadable, error: reason, source: "keychain")
        }
    }

    public func modificationDate() -> Date? {
        attributes()?[kSecAttrModificationDate as String] as? Date
    }

    public func itemExists() -> Bool { attributes() != nil }

    /// Attributes only: kSecReturnData is not requested, so this neither prompts nor touches the secret.
    private func attributes() -> [String: Any]? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnAttributes as String: true,
        ]
        var out: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess else { return nil }
        return out as? [String: Any]
    }
}

/// Tries each store in order and returns the first one that has something (even if unreadable).
public struct ChainedCredentialStore: CredentialStore {
    public let stores: [any CredentialStore]

    public init(_ stores: [any CredentialStore]) { self.stores = stores }

    /// Keychain first, then the plain file.
    public static func standard(paths: ClaudePaths) -> ChainedCredentialStore {
        ChainedCredentialStore([
            KeychainCredentialStore(service: paths.keychainService),
            FileCredentialStore(path: paths.credentialsFile),
        ])
    }

    public func read() -> CredentialReadResult {
        for store in stores {
            let result = store.read()
            if result.status != .notFound { return result }
        }
        return CredentialReadResult(status: .notFound)
    }

    public func modificationDate() -> Date? {
        for store in stores {
            if let date = store.modificationDate() { return date }
        }
        return nil
    }
}

enum SecurityTool {
    enum Outcome {
        case found(Data)
        case notFound
        case failed(String)
    }

    /// `security find-generic-password -s <service> -w`. The secret only travels through a pipe
    /// (never argv, never a file) and is returned to the caller unlogged.
    static func findGenericPassword(service: String, timeout: TimeInterval) -> Outcome {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service, "-w"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return .failed("security tool unavailable")
        }

        // A locked keychain makes the tool wait for the user; give up instead of hanging forever.
        let killer = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        killer.cancel()

        if process.terminationReason == .uncaughtSignal { return .failed("security tool timed out") }
        switch process.terminationStatus {
        case 0:
            return data.isEmpty ? .failed("empty keychain item") : .found(data)
        case 44: // errSecItemNotFound
            return .notFound
        default:
            return .failed("security exit \(process.terminationStatus)")
        }
    }
}
