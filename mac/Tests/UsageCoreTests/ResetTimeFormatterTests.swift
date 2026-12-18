import Foundation
import Testing
@testable import UsageCore

struct ResetTimeFormatterTests {
    @Test("FR-04: same day → time only; rounds 17:29:59.76 up to 5:30 PM")
    func sameDay() {
        let resetsAt = TestData.utc(2026, 12, 3, 8, 29, 59, ms: 760)
        #expect(ResetTimeFormatter.format(resetsAt, now: TestData.now, timeZone: TestData.seoul) == "Resets at 5:30 PM")
    }

    @Test("FR-04: other day → weekday, month, day, exactly as in the reference image")
    func otherDay() {
        let resetsAt = TestData.utc(2026, 12, 7, 6, 59, 59, ms: 760)
        #expect(ResetTimeFormatter.format(resetsAt, now: TestData.now, timeZone: TestData.seoul) == "Resets Mon, Dec 7 at 4:00 PM")
    }

    @Test func dayBoundaryIsEvaluatedInTheTargetTimeZone() {
        // 15:30 UTC on Dec 3 is 00:30 KST on Dec 4 → not "today" in Seoul.
        let resetsAt = TestData.utc(2026, 12, 3, 15, 30)
        #expect(ResetTimeFormatter.format(resetsAt, now: TestData.now, timeZone: TestData.seoul) == "Resets Fri, Dec 4 at 12:30 AM")
    }

    @Test func missingResetTimeGivesEmptyText() {
        #expect(ResetTimeFormatter.format(nil, now: TestData.now, timeZone: TestData.seoul) == "")
    }

    @Test func clockFormat() {
        #expect(ResetTimeFormatter.formatClock(TestData.now, timeZone: TestData.seoul) == "1:57 PM")
    }

    @Test(arguments: [(29, 0, 29), (29, 30, 30), (29, 59, 30)])
    func roundsToNearestMinute(minute: Int, second: Int, expectedMinute: Int) {
        let rounded = ResetTimeFormatter.roundToMinute(TestData.utc(2026, 12, 3, 8, minute, second))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(calendar.component(.minute, from: rounded) == expectedMinute)
    }
}
