import Foundation
import UsageCore

/// Last good API response (usage numbers only — the response contains no credentials), so the
/// UI has values immediately after a restart (NFR-06).
struct UsageCache {
    private struct Entry: Codable {
        let fetchedAt: Date
        let rawJson: String

        enum CodingKeys: String, CodingKey {
            case fetchedAt = "FetchedAt"
            case rawJson = "RawJson"
        }
    }

    let path: String

    func load() -> (limits: [UsageLimit], fetchedAt: Date)? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let entry = try decoder.decode(Entry.self, from: data)
            if entry.rawJson.isEmpty { return nil }
            return (try UsageParser.parse(entry.rawJson), entry.fetchedAt)
        } catch {
            Log.warn("Usage cache unreadable: \(type(of: error))")
            return nil
        }
    }

    func save(rawJSON: Data, fetchedAt: Date) {
        do {
            let directory = (path as NSString).deletingLastPathComponent
            try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let entry = Entry(fetchedAt: fetchedAt, rawJson: String(decoding: rawJSON, as: UTF8.self))
            try encoder.encode(entry).write(to: URL(fileURLWithPath: path), options: .atomic)
        } catch {
            Log.warn("Saving usage cache failed: \(type(of: error))")
        }
    }
}
