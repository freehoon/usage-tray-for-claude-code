import Foundation

/// Shared with the Windows tests: harness/fixtures/*.json at the repository root.
enum TestData {
    static func fixturePath(_ name: String, file: String = #filePath) -> String {
        URL(fileURLWithPath: file)
            .deletingLastPathComponent() // UsageCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // mac
            .deletingLastPathComponent() // repository root
            .appendingPathComponent("harness/fixtures/\(name)").path
    }

    static func fixture(_ name: String) -> Data {
        FileManager.default.contents(atPath: fixturePath(name)) ?? Data()
    }

    static let seoul = TimeZone(identifier: "Asia/Seoul")!

    static func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0, ms: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
        return date.addingTimeInterval(Double(ms) / 1000)
    }

    /// 2026-12-03 13:57 KST — the moment the live fixture was captured.
    static let now = utc(2026, 12, 3, 4, 57)

    static func temporaryDirectory() -> String {
        let dir = (NSTemporaryDirectory() as NSString).appendingPathComponent("cut-" + UUID().uuidString)
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        return dir
    }
}

/// Counts calls and answers with a canned response instead of the network.
final class StubTransport: @unchecked Sendable {
    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    private let respond: @Sendable (URLRequest) throws -> (Data, HTTPURLResponse)

    init(status: Int = 200, body: Data = Data("{}".utf8), headers: [String: String] = [:]) {
        respond = { request in
            (body, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!)
        }
    }

    init(error: Error) {
        respond = { _ in throw error }
    }

    var requests: [URLRequest] {
        lock.withLock { _requests }
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lock.withLock { _requests.append(request) }
        return try respond(request)
    }
}
