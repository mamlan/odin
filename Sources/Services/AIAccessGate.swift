import Foundation

// Whether the person can open their AI apps right now, once they've thought it through. Pure so
// the rule is testable; the code that actually opens the apps lives in FocusSessionActions.
enum AIAccessGate {
    enum Decision: Equatable {
        /// Under budget: thinking it through is enough.
        case open
        /// Budget is used up, but an override is left — opening costs one.
        case needsOverride(remaining: Int)
        /// Budget and overrides are both used up. Nothing opens until tomorrow.
        case exhausted
    }

    /// How long thinking it through opens the apps for. DeviceActivity's shortest schedule is 15
    /// minutes, which is what sets this.
    static let accessWindowMinutes = 15

    static func decision(budgetUsedUp: Bool, overridesRemaining: Int) -> Decision {
        guard budgetUsedUp else { return .open }
        return overridesRemaining > 0 ? .needsOverride(remaining: overridesRemaining) : .exhausted
    }
}
