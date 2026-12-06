import XCTest
@testable import OdinApp

@MainActor
final class FollowUpTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let draft = AIFollowUp.Draft(task: "Debug", breadcrumb: "Coding \u{203A} Debug", guess: "The list is empty", need: .hint)

    private func makeDefaults() -> UserDefaults {
        let name = "FollowUpTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    private func followUp(dueIn seconds: TimeInterval) -> AIFollowUp {
        AIFollowUp(dueAt: now.addingTimeInterval(seconds), draft: draft)
    }

    func testNothingIsAskedBeforeTheAppsClose() {
        let store = FollowUpStore(defaults: makeDefaults())
        store.add(followUp(dueIn: 900), now: now)
        XCTAssertNil(store.due)
        store.refresh(now: now.addingTimeInterval(900))
        XCTAssertNotNil(store.due)
    }

    func testAStaleQuestionIsDropped() {
        let store = FollowUpStore(defaults: makeDefaults())
        store.add(followUp(dueIn: 0), now: now)
        store.refresh(now: now.addingTimeInterval(AIFollowUp.lifetime + 1))
        XCTAssertNil(store.due)
        XCTAssertTrue(store.pending.isEmpty)
    }

    func testTheOldestIsAskedFirstAndOnlyAFewAreKept() {
        let store = FollowUpStore(defaults: makeDefaults())
        let all = (0..<(FollowUpStore.capacity + 1)).map { followUp(dueIn: TimeInterval($0)) }
        all.forEach { store.add($0, now: now) }
        store.refresh(now: now.addingTimeInterval(100))
        XCTAssertEqual(store.pending.count, FollowUpStore.capacity)
        XCTAssertEqual(store.due?.id, all[1].id)
        store.remove(all[1].id, now: now.addingTimeInterval(100))
        XCTAssertEqual(store.due?.id, all[2].id)
    }

    func testQuestionsSurviveARelaunch() {
        let defaults = makeDefaults()
        FollowUpStore(defaults: defaults).add(followUp(dueIn: 900), now: now)
        XCTAssertEqual(FollowUpStore(defaults: defaults).pending.count, 1)
    }

    func testTheJournalEntryHoldsTheWholeLoop() {
        let body = followUp(dueIn: 0).journalBody(verdict: .partly, learned: "  It loads late  ")
        XCTAssertTrue(body.contains("My guess: The list is empty"))
        XCTAssertTrue(body.contains("Was it right? Partly"))
        XCTAssertTrue(body.hasSuffix("What I learned: It loads late"))
    }

    func testEachNeedAsksTheAIForSomethingDifferent() {
        let topic = ProblemGuideCatalog.categories[0].topics[0]
        let requests = AINeed.allCases.map { $0.request(for: topic) }
        XCTAssertEqual(Set(requests).count, AINeed.allCases.count)
        XCTAssertEqual(AINeed.check.request(for: topic), topic.request)
    }
}
