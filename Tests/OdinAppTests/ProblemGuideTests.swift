import XCTest
@testable import OdinApp

final class ProblemGuideTests: XCTestCase {
    private var topics: [GuideTopic] { ProblemGuideCatalog.categories.flatMap(\.topics) }

    private var paths: [GuidePath] {
        ProblemGuideCatalog.categories.flatMap { category in
            category.topics.flatMap { topic in
                topic.focuses.map { GuidePath(category: category, topic: topic, focus: $0) }
            }
        }
    }

    func testEveryChoiceLeadsSomewhere() {
        for category in ProblemGuideCatalog.categories {
            XCTAssertGreaterThanOrEqual(category.topics.count, 2, category.id)
        }
        for topic in topics {
            XCTAssertEqual(topic.focuses.count, 3, topic.id)
            XCTAssertFalse(topic.request.isEmpty, topic.id)
        }
    }

    func testIdsAreUniqueAmongSiblings() {
        let categories = ProblemGuideCatalog.categories
        XCTAssertEqual(Set(categories.map(\.id)).count, categories.count)
        for category in categories {
            XCTAssertEqual(Set(category.topics.map(\.id)).count, category.topics.count, category.id)
        }
        for topic in topics {
            XCTAssertEqual(Set(topic.focuses.map(\.id)).count, topic.focuses.count, topic.id)
        }
    }

    func testEveryPathAsksThreeCompleteQuestionsWithANudgeForTheStuckPart() {
        for path in paths {
            XCTAssertEqual(path.steps.count, 3)
            for step in path.steps {
                XCTAssertFalse(step.title.isEmpty || step.prompt.isEmpty || step.placeholder.isEmpty, path.breadcrumb)
            }
            XCTAssertNotNil(path.focus.step.hint, path.breadcrumb)
        }
    }

    func testNoTwoSituationsShareTheSameQuestion() {
        let prompts = paths.map(\.focus.step.prompt)
        XCTAssertEqual(Set(prompts).count, prompts.count)
    }

    func testEveryExampleAnswerWouldBeAccepted() {
        for path in paths {
            for step in path.steps {
                XCTAssertTrue(GuideAnswer.isEnough(step.placeholder), step.placeholder)
            }
        }
    }

    func testShortAnswersAreNotEnough() {
        XCTAssertFalse(GuideAnswer.isEnough(""))
        XCTAssertFalse(GuideAnswer.isEnough("it broke"))
        XCTAssertFalse(GuideAnswer.isEnough("a b c"))
        XCTAssertTrue(GuideAnswer.isEnough("the list is empty"))
    }

    func testTheCopiedQuestionCarriesTheWorkAndAsksForHelpNotAnAnswer() {
        let path = paths[0]
        let text = path.question(answers: ["It should save", "  ", "The request returns late"], need: .check)
        XCTAssertTrue(text.contains(path.breadcrumb))
        XCTAssertTrue(text.contains("It should save"))
        XCTAssertTrue(text.contains("The request returns late"))
        XCTAssertFalse(text.contains(path.focus.step.title), "a blank answer is left out")
        XCTAssertTrue(text.hasSuffix(path.topic.request))
    }
}
