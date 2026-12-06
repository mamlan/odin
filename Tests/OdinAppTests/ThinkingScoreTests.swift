import XCTest
@testable import OdinApp

final class ThinkingScoreTests: XCTestCase {
    private let journaled = ScoreDay(journaled: true)
    private let full = ScoreDay(journaled: true, solvedPuzzle: true, readPassage: true)
    private let over = ScoreDay(journaled: true, aiUses: 20)

    private func final(_ days: [ScoreDay]) -> Double { ThinkingScore.replay(days).last ?? ThinkingScore.startingScore }
    private func repeating(_ day: ScoreDay, _ count: Int) -> [ScoreDay] { Array(repeating: day, count: count) }

    func testEveryoneStartsAtSeventy() {
        XCTAssertEqual(final([ScoreDay()]), 70)
    }

    func testADayCountsOnlyWithJournalingWithinTheLimit() {
        XCTAssertEqual(final([journaled]), 71)
        XCTAssertEqual(final([ScoreDay(solvedPuzzle: true, readPassage: true)]), 70, "boosts need a day that counts")
        XCTAssertEqual(final([ScoreDay(journaled: true, aiUses: 15)]), 71, "at the limit is within it")
        XCTAssertEqual(final([ScoreDay(journaled: true, aiUses: 16)]), 70)
    }

    func testADayWithoutBlockingEarnsNothingNotEvenBoosts() {
        XCTAssertEqual(final([ScoreDay(journaled: true, solvedPuzzle: true, readPassage: true, blocking: false)]), 70)
        XCTAssertEqual(final([journaled, ScoreDay(journaled: true, blocking: false)]), 71)
    }

    func testPuzzlesAndReadingBoostACountingDay() {
        XCTAssertEqual(final([ScoreDay(journaled: true, solvedPuzzle: true)]), 71.5)
        XCTAssertEqual(final([full]), 72)
    }

    func testTheLimitIsTheirOwnButNeverAboveTheCap() {
        XCTAssertEqual(ThinkingScore.limit(forDailyLimit: 5), 5)
        XCTAssertEqual(ThinkingScore.limit(forDailyLimit: 100), 15)
    }

    func testOneDayOverIsForgivenAndRepeatsCostTwo() {
        XCTAssertEqual(final([over]), 70)
        XCTAssertEqual(final([over, over]), 68)
        XCTAssertEqual(final([over, over, over]), 66)
        XCTAssertEqual(final([over, journaled, over]), 71, "days apart aren't in a row")
    }

    func testPointsAreHarderAboveEightyFiveAndNinetyOne() {
        XCTAssertEqual(ThinkingScore.adding(1.5, to: 85), 86, accuracy: 0.0001)
        XCTAssertEqual(ThinkingScore.adding(2, to: 91), 92, accuracy: 0.0001)
        XCTAssertEqual(ThinkingScore.adding(2.5, to: 84), 86, accuracy: 0.0001, "only the part above 85 costs more")
        XCTAssertEqual(ThinkingScore.adding(500, to: 70), 100)
    }

    func testThePaceToTheTop() {
        XCTAssertLessThan(final(repeating(full, 20)), 100)
        XCTAssertEqual(final(repeating(full, 21)), 100, accuracy: 0.0001)
        XCTAssertLessThan(final(repeating(journaled, 41)), 100)
        XCTAssertEqual(final(repeating(journaled, 42)), 100, accuracy: 0.0001)
    }

    func testOnlyWholePointsAreShown() {
        XCTAssertEqual(ThinkingScore.displayed(71.5), 71)
        XCTAssertEqual(ThinkingScore.displayed(85.999999999), 86)
    }

    func testHistoryBeforeAnyRecordIsTheStartingScore() {
        let history = ThinkingScoreHistory(days: [journaled, journaled])
        XCTAssertEqual(history.current, 72)
        XCTAssertEqual(history.score(daysAgo: 1), 71)
        XCTAssertEqual(history.score(daysAgo: 5), 70)
    }
}
