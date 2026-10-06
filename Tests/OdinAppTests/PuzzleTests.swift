import XCTest
@testable import OdinApp

final class PuzzleBankTests: XCTestCase {
    func testBankIsWellFormed() {
        let puzzles = PuzzleBank.all
        XCTAssertGreaterThanOrEqual(puzzles.count, 90)
        XCTAssertEqual(puzzles.map(\.id), Array(1...puzzles.count), "ids are sequential")
        XCTAssertEqual(Set(puzzles.map(\.prompt)).count, puzzles.count, "no duplicate prompts")
        for puzzle in puzzles {
            XCTAssertFalse(puzzle.answer.isEmpty, "#\(puzzle.id) has no answer")
            XCTAssertFalse(puzzle.hint.isEmpty, "#\(puzzle.id) has no hint")
        }
    }

    func testEveryPuzzleAcceptsItsOwnAnswerAndAliases() {
        for puzzle in PuzzleBank.all {
            for accepted in [puzzle.answer] + puzzle.aliases {
                XCTAssertTrue(PuzzleAnswerMatcher.isCorrect(accepted, for: puzzle), "#\(puzzle.id) rejects \"\(accepted)\"")
            }
        }
    }

    func testNoPuzzleAcceptsNothingOrNonsense() {
        for puzzle in PuzzleBank.all {
            XCTAssertFalse(PuzzleAnswerMatcher.isCorrect("", for: puzzle), "#\(puzzle.id) accepts an empty answer")
            XCTAssertFalse(PuzzleAnswerMatcher.isCorrect("   ", for: puzzle), "#\(puzzle.id) accepts whitespace")
            XCTAssertFalse(PuzzleAnswerMatcher.isCorrect("zzzzqq", for: puzzle), "#\(puzzle.id) accepts nonsense")
        }
    }
}

final class PuzzleAnswerMatcherTests: XCTestCase {
    private func puzzle(containing text: String) -> Puzzle {
        PuzzleBank.all.first { $0.prompt.contains(text) }!
    }

    private func assertAccepts(_ input: String, _ puzzle: Puzzle, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(PuzzleAnswerMatcher.isCorrect(input, for: puzzle), "should accept \"\(input)\"", file: file, line: line)
    }

    private func assertRejects(_ input: String, _ puzzle: Puzzle, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(PuzzleAnswerMatcher.isCorrect(input, for: puzzle), "should reject \"\(input)\"", file: file, line: line)
    }

    func testSynonymsForTheSameAnswer() {
        let photo = puzzle(containing: "shoots her husband")
        for answer in ["She took a picture", "a photograph", "PHOTO!", "she took a photo"] { assertAccepts(answer, photo) }
        assertRejects("she shot him", photo)
    }

    func testNumbersWordsAndDigitsAreInterchangeable() {
        let sheep = puzzle(containing: "17 sheep")
        assertAccepts("nine", sheep); assertAccepts("9", sheep); assertAccepts("Nine.", sheep)
        assertRejects("8", sheep); assertRejects("99", sheep)
    }

    func testCompoundNumbersAndDecimals() {
        let consecutive = puzzle(containing: "three consecutive whole numbers")
        assertAccepts("twenty-five", consecutive); assertAccepts("twenty five", consecutive); assertAccepts("25", consecutive)
        assertRejects("24", consecutive)

        let clock = puzzle(containing: "3:15")
        assertAccepts("7.5", clock); assertAccepts("7.5 degrees", clock)
        assertRejects("7", clock); assertRejects("8", clock)
    }

    func testIgnoresCaseArticlesPunctuationAndExtraWords() {
        let hole = puzzle(containing: "The more you take from me")
        assertAccepts("A HOLE", hole); assertAccepts("it's a hole", hole); assertAccepts("I think it is a hole", hole)
        assertRejects("a pit stop on the way to the long hole in the road today ok", hole)
    }

    func testSpacingAndPlurals() {
        let teapot = puzzle(containing: "begins with T, ends with T")
        assertAccepts("tea pot", teapot); assertAccepts("A TEAPOT", teapot)
        let rooster = puzzle(containing: "rooster lays an egg")
        assertAccepts("Roosters don't lay eggs", rooster); assertAccepts("neither", rooster)
    }

    func testTheBatAndBallAnswerIs5Cents() {
        let ball = puzzle(containing: "bat and a ball")
        assertAccepts("5 cents", ball); assertAccepts("$0.05", ball); assertAccepts("five cents", ball)
        assertRejects("10 cents", ball); assertRejects("15", ball)
    }
}
