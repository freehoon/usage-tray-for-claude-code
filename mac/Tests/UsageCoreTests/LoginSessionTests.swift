import Foundation
import Testing
@testable import UsageCore

struct LoginSessionTests {
    let login = Date(timeIntervalSince1970: 1_796_423_440)

    @Test("FR-10: start 17 s after login (seen on 2026-12-05 07:30) → login launch")
    func soonAfterLogin() {
        #expect(LoginSession.isSoonAfterLogin(start: login.addingTimeInterval(17), loginAt: login))
    }

    @Test func atTheWindowEdge() {
        #expect(LoginSession.isSoonAfterLogin(start: login.addingTimeInterval(120), loginAt: login))
        #expect(!LoginSession.isSoonAfterLogin(start: login.addingTimeInterval(121), loginAt: login))
    }

    @Test func slightlyBeforeTheRecordedSecond() {
        #expect(LoginSession.isSoonAfterLogin(start: login.addingTimeInterval(-1), loginAt: login))
        #expect(!LoginSession.isSoonAfterLogin(start: login.addingTimeInterval(-60), loginAt: login))
    }

    @Test func unknownLoginTimeIsNotALoginLaunch() {
        #expect(!LoginSession.isSoonAfterLogin(start: login, loginAt: nil))
    }

    @Test func consoleLoginTimeIsInThePastWhenPresent() {
        if let time = LoginSession.consoleLoginTime() { #expect(time <= Date()) }
    }
}
