import XCTest
@testable import OdinApp

final class ProfileMetricsTests: XCTestCase {
    private let quiet = DayActivity()

    private func days(_ count: Int = 60, _ make: (Int) -> DayActivity) -> [DayActivity] {
        (0..<count).map(make)
    }

    private func compute(_ days: [DayActivity], scores: [Int] = [], goal: Int = 30, latest: Double? = nil, previous: Double? = nil) -> ProfileMetrics {
        ProfileMetrics.compute(days: days, scores: scores, goalMinutes: goal, latestAssessment: latest, previousAssessment: previous)
    }

    func testNoHistoryGivesNoNumbers() {
        XCTAssertEqual(compute(days { _ in quiet }), ProfileMetrics())
    }

    func testTheHeadlineIsTheLatestScoreComparedWithYesterday() {
        let metrics = compute(days { _ in quiet }, scores: [70, 71, 73])
        XCTAssertEqual(metrics.thinkingScore, .init(value: 73, delta: 2))
        XCTAssertEqual(metrics.trend, [70, 71, 73])
    }

    func testAFirstDayHasAScoreButNoTrendOrComparison() {
        let metrics = compute(days { _ in quiet }, scores: [70])
        XCTAssertEqual(metrics.thinkingScore, .init(value: 70, delta: nil))
        XCTAssertTrue(metrics.trend.isEmpty)
    }

    func testFocusAveragesOverAtLeastAWeek() {
        var history = days { _ in quiet }
        history[0] = DayActivity(independentMinutes: 30)
        // One full day against the 7-day floor, not against 30 days or 1 day.
        XCTAssertEqual(compute(history).focus.value, 14)
    }

    func testReflectionIsJournalingOnEveryOtherDay() {
        var history = days { _ in quiet }
        for i in 0..<7 { history[i] = DayActivity(independentMinutes: 10, journaled: i < 3) }
        XCTAssertEqual(compute(history, goal: 20).reflection.value, 86) // 3 / 3.5

        let everyDay = days { _ in DayActivity(independentMinutes: 5, journaled: true) }
        XCTAssertEqual(compute(everyDay, goal: 20).reflection.value, 100, "capped at 100")
    }

    func testFocusIsCreditTowardTheDailyGoal() {
        let history = days(7) { _ in DayActivity(independentMinutes: 10) }
        XCTAssertEqual(compute(history, goal: 20).focus.value, 50)
    }

    func testAIDependenceIsShareOfLoggedTime() {
        var history = days { _ in quiet }
        history[0] = DayActivity(independentMinutes: 70, aiMinutes: 30)
        XCTAssertEqual(compute(history).aiDependence.value, 30)
    }

    func testTheTrendCoversAtMostThirtyDays() {
        XCTAssertEqual(compute(days { _ in quiet }, scores: Array(repeating: 70, count: 45)).trend.count, 30)
    }

    func testChangesCompareAgainstThePreviousThirtyDays() {
        let history = days { $0 < 30 ? DayActivity(independentMinutes: 30) : DayActivity(aiMinutes: 45) }
        let metrics = compute(history)
        XCTAssertEqual(metrics.aiDependence.delta, -100)
        XCTAssertEqual(metrics.focus.delta, 100)
    }

    func testShortHistoryHasNoComparison() {
        let history = days(20) { _ in DayActivity(independentMinutes: 10) }
        XCTAssertNil(compute(history).aiDependence.delta)
    }

    func testANewUserIsNotScoredAgainstDaysBeforeTheyStarted() {
        var history = days { _ in quiet }
        for i in 0..<10 { history[i] = DayActivity(independentMinutes: 30) }
        XCTAssertEqual(compute(history).focus.value, 100, "meeting the goal every day since starting, not 10/30")
    }

    func testAssessmentValueAndChange() {
        let none = days { _ in quiet }
        XCTAssertEqual(compute(none, latest: 71.6, previous: 64.2).reasoning, .init(value: 72, delta: 8))
        XCTAssertEqual(compute(none, latest: 70, previous: nil).reasoning, .init(value: 70, delta: nil))
        XCTAssertEqual(compute(none).reasoning, .init(value: nil, delta: nil))
    }

    func testAZeroGoalDoesNotDivideByZero() {
        let history = days { _ in DayActivity(independentMinutes: 10) }
        XCTAssertEqual(compute(history, goal: 0).focus.value, 100)
    }
}
