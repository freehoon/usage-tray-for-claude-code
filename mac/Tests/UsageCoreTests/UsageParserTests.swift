import Foundation
import Testing
@testable import UsageCore

struct UsageParserTests {
    @Test("FR-01, FR-03: live response yields the three rows of the reference image")
    func liveResponse() throws {
        let limits = try UsageParser.parse(TestData.fixture("usage-live-2026-12-03.json"))

        #expect(limits.count == 3)
        #expect(limits[0].kind == "session")
        #expect(limits[0].label == "Session (5hr)")
        #expect(limits[0].percent == 15)
        #expect(abs(limits[0].percentPrecise - 14.5) < 0.001)
        let expected = TestData.utc(2026, 12, 3, 8, 29, 59, ms: 760)
        #expect(abs(limits[0].resetsAt!.timeIntervalSince(expected)) < 0.002)

        #expect(limits[1].kind == "weekly_all")
        #expect(limits[1].label == "Weekly (7 day)")
        #expect(limits[1].percent == 56)

        #expect(limits[2].kind == "weekly_scoped")
        #expect(limits[2].label == "Fable limit")
        #expect(limits[2].percent == 75)
        #expect(limits[2].severity == "warning")
        #expect(!limits[2].isCritical)
    }

    @Test("FR-01 fallback: legacy shape without limits array")
    func legacyShape() throws {
        let limits = try UsageParser.parse(TestData.fixture("usage-legacy.json"))

        #expect(limits.map(\.label) == ["Session (5hr)", "Weekly (7 day)", "Opus limit"])
        #expect(limits.map(\.percent) == [42, 61, 12])
        #expect(abs(limits[1].percentPrecise - 61.4) < 0.001)
    }

    @Test("NFR-03: edge cases are tolerated and unknown kinds still shown")
    func edgeCases() throws {
        let limits = try UsageParser.parse(TestData.fixture("usage-critical.json"))

        #expect(limits.count == 4) // entry without percent and non-object entry are skipped
        #expect(limits[0].isCritical)
        #expect(limits[2].label == "Cowork limit")      // surface-scoped
        #expect(limits[3].label == "Monthly credits")   // unknown kind, prettified
        #expect(limits[3].resetsAt == nil)
        #expect(abs(limits[3].percentPrecise - 5) < 0.001) // falls back to percent
    }

    @Test func emptyResponseGivesNoRows() throws {
        #expect(try UsageParser.parse(TestData.fixture("usage-empty.json")).isEmpty)
        #expect(try UsageParser.parse("{}").isEmpty)
    }

    @Test("FR-12 ParseError path")
    func garbageThrows() {
        #expect(throws: UsageFormatError.notAnObject) { try UsageParser.parse("[1,2,3]") }
        #expect(throws: UsageFormatError.notJSON) { try UsageParser.parse("<html>Bad gateway</html>") }
    }

    @Test func percentIsRoundedHalfAwayFromZero() throws {
        let limits = try UsageParser.parse(#"{"limits":[{"kind":"session","percent_precise":14.5}]}"#)
        #expect(limits[0].percent == 15)
    }

    @Test func resetTimeWithoutFractionalSecondsIsParsed() throws {
        let limits = try UsageParser.parse(#"{"limits":[{"kind":"session","percent":1,"resets_at":"2026-12-03T05:30:00+00:00"}]}"#)
        #expect(limits[0].resetsAt == TestData.utc(2026, 12, 3, 5, 30))
    }

    @Test(arguments: [("weekly_scoped", "Weekly scoped"), ("x", "X"), ("_", "Limit")])
    func prettify(kind: String, expected: String) {
        #expect(UsageParser.prettify(kind) == expected)
    }
}
