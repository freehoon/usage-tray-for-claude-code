import Foundation

public enum ResetTimeFormatter {
    /// "Resets at 5:30 PM" when the reset is later today (in `timeZone`), otherwise
    /// "Resets Mon, Dec 7 at 4:00 PM". Rounded to the nearest minute, because the API reports
    /// e.g. 08:29:59.76Z for a 08:30 reset.
    public static func format(_ resetsAt: Date?, now: Date, timeZone: TimeZone) -> String {
        guard let resetsAt else { return "" }

        let rounded = roundToMinute(resetsAt)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = string(rounded, "h:mm a", timeZone)

        return calendar.isDate(rounded, inSameDayAs: now)
            ? "Resets at \(time)"
            : "Resets \(string(rounded, "EEE, MMM d", timeZone)) at \(time)"
    }

    /// "4:57 PM" in the given zone.
    public static func formatClock(_ value: Date, timeZone: TimeZone) -> String {
        string(value, "h:mm a", timeZone)
    }

    static func roundToMinute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: ((date.timeIntervalSince1970 + 30) / 60).rounded(.down) * 60)
    }

    private static func string(_ date: Date, _ format: String, _ timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX") // English, like the reference image
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
