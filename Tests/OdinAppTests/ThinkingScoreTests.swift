import XCTest
@testable import OdinApp

final class ThinkingScoreTests: XCTestCase {
    func testAnUntouchedDayScoresFull() {
        XCTAssertEqual(ThinkingScore.calculate(independentMinutes: 0, aiMinutes: 0), 100)
    }

    func testTheFirstFiveMinutesOfAIAreFree() {
        XCTAssertEqual(ThinkingScore.calculate(independentMinutes: 0, aiMinutes: 5), 100)
        XCTAssertEqual(ThinkingScore.calculate(independentMinutes: 0, aiMinutes: 3), 100)
    }

    func testAIWithNoIndependentTimeDoesNotCrashToZero() {
        // (0 + 20) / (0 + 20 + (45 - 5)) = 1/3
        XCTAssertEqual(ThinkingScore.calculate(independentMinutes: 0, aiMinutes: 45), 33)
    }

    func testIndependentTimeRaisesTheScore() {
        let without = ThinkingScore.calculate(independentMinutes: 0, aiMinutes: 45)
        let with = ThinkingScore.calculate(independentMinutes: 40, aiMinutes: 45)
        XCTAssertGreaterThan(with, without)
        XCTAssertEqual(with, 60) // 60 / (60 + 40)
    }

    func testScoreStaysWithinZeroToOneHundred() {
        for independent in stride(from: 0, through: 600, by: 37) {
            for ai in stride(from: 0, through: 600, by: 41) {
                let score = ThinkingScore.calculate(independentMinutes: independent, aiMinutes: ai)
                XCTAssertTrue((0...100).contains(score), "\(independent)/\(ai) -> \(score)")
            }
        }
    }
}
