import Foundation

enum SharedFile {
    /// Reads a file Claude Code may be rewriting at the same moment: retry briefly, never lock.
    static func read(_ path: String) -> Data? {
        for attempt in 0..<3 {
            if let data = try? Data(contentsOf: URL(fileURLWithPath: path)) { return data }
            if !FileManager.default.fileExists(atPath: path) { return nil }
            if attempt < 2 { Thread.sleep(forTimeInterval: 0.12) }
        }
        return nil
    }
}
