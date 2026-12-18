import Foundation

public enum UsageStatus: String, CaseIterable, Sendable {
    case loading = "Loading"
    case ok = "Ok"
    case notLoggedIn = "NotLoggedIn"
    case tokenExpired = "TokenExpired"
    case unauthorized = "Unauthorized"
    case forbidden = "Forbidden"
    case rateLimited = "RateLimited"
    case networkError = "NetworkError"
    case apiError = "ApiError"
    case parseError = "ParseError"

    /// Case-insensitive lookup for `--simulate`.
    public init?(name: String) {
        guard let match = UsageStatus.allCases.first(where: { $0.rawValue.lowercased() == name.lowercased() }) else { return nil }
        self = match
    }
}

/// Result of a single probe (credentials → API → parse).
public struct ProbeResult: Sendable {
    public var status: UsageStatus
    public var limits: [UsageLimit]
    public var account: AccountInfo?
    public var rawJSON: Data?
    public var retryAfter: TimeInterval?
    public var detail: String?
    public var httpStatus: Int?
    public var credentials: CredentialReadResult?
    public var duration: TimeInterval?

    public init(status: UsageStatus, limits: [UsageLimit] = [], account: AccountInfo? = nil, rawJSON: Data? = nil,
                retryAfter: TimeInterval? = nil, detail: String? = nil, httpStatus: Int? = nil,
                credentials: CredentialReadResult? = nil, duration: TimeInterval? = nil) {
        self.status = status
        self.limits = limits
        self.account = account
        self.rawJSON = rawJSON
        self.retryAfter = retryAfter
        self.detail = detail
        self.httpStatus = httpStatus
        self.credentials = credentials
        self.duration = duration
    }
}

/// What the UI shows. On failure, `limits` keeps the last good values.
public struct UsageState: Equatable, Sendable {
    public var status: UsageStatus
    public var limits: [UsageLimit]
    public var account: AccountInfo?
    public var dataFetchedAt: Date?
    public var checkedAt: Date?
    public var retryAfter: TimeInterval?
    public var detail: String?

    public init(status: UsageStatus, limits: [UsageLimit], account: AccountInfo?, dataFetchedAt: Date?, checkedAt: Date?,
                retryAfter: TimeInterval? = nil, detail: String? = nil) {
        self.status = status
        self.limits = limits
        self.account = account
        self.dataFetchedAt = dataFetchedAt
        self.checkedAt = checkedAt
        self.retryAfter = retryAfter
        self.detail = detail
    }

    public static func initial(account: AccountInfo?) -> UsageState {
        UsageState(status: .loading, limits: [], account: account, dataFetchedAt: nil, checkedAt: nil)
    }

    /// Showing values from an earlier successful fetch while the latest attempt failed.
    public var isStale: Bool { status != .ok && status != .loading && !limits.isEmpty }

    public var isLoggedIn: Bool { status != .notLoggedIn }
}

public enum StatusText {
    /// User-facing (Korean) message for a status, or nil when nothing needs saying.
    public static func message(for status: UsageStatus, retryAfter: TimeInterval? = nil) -> String? {
        switch status {
        case .ok: return nil
        case .loading: return "사용량을 불러오는 중…"
        case .notLoggedIn: return "Claude Code 로그인 정보가 없습니다. 터미널에서 claude를 실행해 /login 하세요."
        case .tokenExpired: return "로그인 토큰이 만료되었습니다. Claude Code나 Claude 앱을 실행하면 자동으로 갱신됩니다."
        case .unauthorized: return "인증이 거부되었습니다(401). Claude Code에서 다시 로그인하세요."
        case .forbidden: return "이 계정으로는 사용량을 조회할 수 없습니다(403)."
        case .rateLimited:
            if let retryAfter { return "요청이 많아 \(formatWait(retryAfter)) 후 다시 시도합니다." }
            return "요청이 많아 잠시 후 다시 시도합니다."
        case .networkError: return "사용량 서버에 연결할 수 없습니다. 네트워크를 확인하세요."
        case .apiError: return "사용량 서버 오류입니다. 잠시 후 다시 시도합니다."
        case .parseError: return "사용량 응답 형식을 해석하지 못했습니다. 앱 업데이트가 필요할 수 있습니다."
        }
    }

    public static func formatWait(_ seconds: TimeInterval) -> String {
        if seconds < 60 { return "\(max(1, Int(seconds.rounded(.up))))초" }
        if seconds < 3600 { return "\(Int((seconds / 60).rounded(.up)))분" }
        return "\(Int(seconds / 3600))시간 \(Int(seconds.truncatingRemainder(dividingBy: 3600) / 60))분"
    }
}
