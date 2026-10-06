import XCTest
@testable import OdinApp

final class AssessmentScheduleTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    func testNeverTakenMeansDueNow() {
        XCTAssertTrue(AssessmentSchedule.isDue(lastTaken: nil, now: date(6), calendar: calendar))
        XCTAssertEqual(AssessmentSchedule.daysUntilDue(lastTaken: nil, now: date(6), calendar: calendar), 0)
    }

    func testNotDueBeforeAFullWeek() {
        let taken = date(4)
        XCTAssertFalse(AssessmentSchedule.isDue(lastTaken: taken, now: date(4, hour: 23), calendar: calendar))
        XCTAssertFalse(AssessmentSchedule.isDue(lastTaken: taken, now: date(10), calendar: calendar), "6 days later")
        XCTAssertEqual(AssessmentSchedule.daysUntilDue(lastTaken: taken, now: date(4), calendar: calendar), 7)
        XCTAssertEqual(AssessmentSchedule.daysUntilDue(lastTaken: taken, now: date(10), calendar: calendar), 1)
    }

    func testDueOnTheSameWeekdayNextWeek() {
        let taken = date(4)
        XCTAssertTrue(AssessmentSchedule.isDue(lastTaken: taken, now: date(11), calendar: calendar))
        XCTAssertTrue(AssessmentSchedule.isDue(lastTaken: taken, now: date(20), calendar: calendar), "still due if left for longer")
        XCTAssertEqual(AssessmentSchedule.daysUntilDue(lastTaken: taken, now: date(20), calendar: calendar), 0)
    }

    func testCountsByDayNotByTheHourYouFinished() {
        // Finished in the evening; due again first thing in the morning a week later.
        let eveningTaken = date(4, hour: 21)
        XCTAssertTrue(AssessmentSchedule.isDue(lastTaken: eveningTaken, now: date(11, hour: 7), calendar: calendar))
        XCTAssertFalse(AssessmentSchedule.isDue(lastTaken: eveningTaken, now: date(10, hour: 23), calendar: calendar))
    }
}
