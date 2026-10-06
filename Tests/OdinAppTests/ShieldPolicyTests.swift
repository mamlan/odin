import XCTest
@testable import OdinApp

final class ShieldPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private var later: Date { now.addingTimeInterval(900) }
    private var earlier: Date { now.addingTimeInterval(-900) }

    private func inputs(
        guardActive: Bool = false, budgetUsedUp: Bool = false, scheduleActive: Bool = false,
        focus: Date? = nil, access: Date? = nil
    ) -> ShieldInputs {
        ShieldInputs(now: now, guardActive: guardActive, budgetUsedUp: budgetUsedUp, scheduleActive: scheduleActive,
                     focusSessionEndsAt: focus, accessWindowEndsAt: access)
    }

    func testNothingConfiguredMeansOpen() {
        XCTAssertNil(ShieldPolicy.reason(for: inputs()))
    }

    func testGuardModeShieldsByDefault() {
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true)), .guarded)
    }

    func testAnAccessWindowOpensGuardedBudgetAndScheduledApps() {
        XCTAssertNil(ShieldPolicy.reason(for: inputs(guardActive: true, access: later)))
        XCTAssertNil(ShieldPolicy.reason(for: inputs(guardActive: true, budgetUsedUp: true, access: later)))
        XCTAssertNil(ShieldPolicy.reason(for: inputs(guardActive: true, scheduleActive: true, access: later)))
    }

    func testAnExpiredAccessWindowDoesNothing() {
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, access: earlier)), .guarded)
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, access: now)), .guarded, "ends exactly now = closed")
    }

    func testAFocusSessionBeatsEverythingIncludingAnOpenWindow() {
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(focus: later)), .focusSession(until: later), "even with guard mode off")
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, focus: later, access: later)), .focusSession(until: later))
    }

    func testAnEndedFocusSessionNoLongerBlocks() {
        XCTAssertNil(ShieldPolicy.reason(for: inputs(focus: earlier)))
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, focus: earlier)), .guarded)
    }

    func testBudgetBeatsScheduleBeatsGuard() {
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, budgetUsedUp: true, scheduleActive: true)), .budgetUsedUp)
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(guardActive: true, scheduleActive: true)), .scheduledFocus)
        XCTAssertEqual(ShieldPolicy.reason(for: inputs(budgetUsedUp: true)), .budgetUsedUp, "budget blocks even with guard mode off")
    }

    // MARK: Copy

    func testFocusSessionShieldOffersNoWayAround() {
        let copy = ShieldCopy.make(for: .focusSession(until: later))
        XCTAssertNil(copy.primaryButton)
        XCTAssertTrue(copy.subtitle.contains("blocked until"))
    }

    func testEveryOtherShieldOffersToThinkItThrough() {
        for reason in [ShieldReason.guarded, .budgetUsedUp, .scheduledFocus] {
            XCTAssertEqual(ShieldCopy.make(for: reason).primaryButton, "Think it through", "\(reason)")
            XCTAssertTrue(ShieldCopy.make(for: reason).subtitle.contains("Odin"), "tells people to open Odin, since the shield can't")
        }
    }

    // MARK: Access gate

    func testUnderBudgetThinkingItThroughIsEnough() {
        XCTAssertEqual(AIAccessGate.decision(budgetUsedUp: false, overridesRemaining: 0), .open)
    }

    func testOverBudgetCostsAnOverrideIfOneIsLeft() {
        XCTAssertEqual(AIAccessGate.decision(budgetUsedUp: true, overridesRemaining: 2), .needsOverride(remaining: 2))
    }

    func testOverBudgetWithNoOverridesIsExhausted() {
        XCTAssertEqual(AIAccessGate.decision(budgetUsedUp: true, overridesRemaining: 0), .exhausted)
    }

    func testAccessWindowIsAtLeastTheSystemMinimum() {
        XCTAssertGreaterThanOrEqual(AIAccessGate.accessWindowMinutes, 15)
    }
}
