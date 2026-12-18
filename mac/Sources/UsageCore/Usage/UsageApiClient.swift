import Foundation

public enum FetchStatus: String, Sendable {
    case ok = "Ok"
    case unauthorized = "Unauthorized"
    case forbidden = "Forbidden"
    case rateLimited = "RateLimited"
    case httpError = "HttpError"
    case networkError = "NetworkError"
    case timeout = "Timeout"
    case parseError = "ParseError"
}

public struct UsageFetchResult: Sendable {
    public let status: FetchStatus
    public let limits: [UsageLimit]
    /// The response body (usage numbers only; it carries no credentials).
    public let rawJSON: Data?
    public let httpStatus: Int?
    public let retryAfter: TimeInterval?
    public let error: String?

    public init(status: FetchStatus, limits: [UsageLimit] = [], rawJSON: Data? = nil, httpStatus: Int? = nil,
                retryAfter: TimeInterval? = nil, error: String? = nil) {
        self.status = status
        self.limits = limits
        self.rawJSON = rawJSON
        self.httpStatus = httpStatus
        self.retryAfter = retryAfter
        self.error = error
    }
}

/// Injectable HTTP layer (tests replace it with a stub).
public typealias HTTPTransport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

/// Client for the (undocumented) Claude OAuth usage endpoint. See docs/02-design.md §3.1.
public struct UsageApiClient: Sendable {
    public static let defaultEndpoint = "https://api.anthropic.com/api/oauth/usage"
    public static let betaHeaderValue = "oauth-2025-04-20"
    public static let timeout: TimeInterval = 20

    private let transport: HTTPTransport
    private let endpoint: URL
    private let userAgent: String
    private let now: @Sendable () -> Date

    public init(transport: HTTPTransport? = nil, endpoint: String? = nil, userAgent: String? = nil,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.transport = transport ?? UsageApiClient.urlSessionTransport()
        self.endpoint = URL(string: endpoint ?? UsageApiClient.defaultEndpoint)!
        self.userAgent = userAgent ?? "ClaudeUsageTray/1.0"
        self.now = now
    }

    /// No cache, no cookies, no stored credentials; system proxy settings apply.
    public static func urlSessionTransport() -> HTTPTransport {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        return { request in
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            return (data, http)
        }
    }

    public func fetch(accessToken: String) async -> UsageFetchResult {
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: UsageApiClient.timeout)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(UsageApiClient.betaHeaderValue, forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport(request)
        } catch let error as URLError where error.code == .timedOut {
            return UsageFetchResult(status: .timeout, error: "Request timed out")
        } catch let error as URLError {
            // Only the numeric code: never the request (it carries the Authorization header).
            return UsageFetchResult(status: .networkError, error: "URLError \(error.code.rawValue)")
        } catch {
            return UsageFetchResult(status: .networkError, error: String(describing: type(of: error)))
        }

        let code = response.statusCode
        switch code {
        case 401: return UsageFetchResult(status: .unauthorized, httpStatus: code)
        case 403: return UsageFetchResult(status: .forbidden, httpStatus: code)
        case 429: return UsageFetchResult(status: .rateLimited, httpStatus: code, retryAfter: retryAfter(response))
        case 200..<300: break
        default: return UsageFetchResult(status: .httpError, httpStatus: code, error: "HTTP \(code)")
        }

        do {
            let limits = try UsageParser.parse(data)
            return UsageFetchResult(status: .ok, limits: limits, rawJSON: data, httpStatus: code)
        } catch {
            return UsageFetchResult(status: .parseError, httpStatus: code, error: String(describing: error))
        }
    }

    /// `Retry-After` as seconds or as an HTTP date.
    private func retryAfter(_ response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        if let seconds = Double(value), seconds.isFinite { return max(0, seconds) }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = formatter.date(from: value) else { return nil }
        return max(0, date.timeIntervalSince(now()))
    }
}
