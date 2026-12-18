import Foundation

typealias JsonObject = [String: Any]

enum Json {
    /// Tolerant parse (trailing commas and comments allowed), like the Windows build.
    static func parse(_ data: Data) throws -> Any {
        try JSONSerialization.jsonObject(with: data, options: [.json5Allowed])
    }
}

extension Dictionary where Key == String, Value == Any {
    func obj(_ name: String) -> JsonObject? { self[name] as? JsonObject }

    func str(_ name: String) -> String? { self[name] as? String }

    func num(_ name: String) -> Double? {
        guard let number = self[name] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let value = number.doubleValue
        return value.isFinite ? value : nil
    }

    func long(_ name: String) -> Int64? {
        guard let value = num(name), abs(value) < 9.0e18 else { return nil }
        return Int64(value)
    }

    func date(_ name: String) -> Date? {
        guard let text = str(name) else { return nil }
        return DateParsing.parse(text)
    }
}

enum DateParsing {
    /// ISO 8601 with or without fractional seconds. A value without an offset is taken as UTC.
    static func parse(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: trimmed) { return date }

        let plain = DateFormatter()
        plain.locale = Locale(identifier: "en_US_POSIX")
        plain.timeZone = TimeZone(identifier: "UTC")
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss"] {
            plain.dateFormat = format
            if let date = plain.date(from: trimmed) { return date }
        }
        return nil
    }
}
