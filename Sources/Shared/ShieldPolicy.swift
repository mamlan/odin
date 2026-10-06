import Foundation

// The single place that decides whether the AI apps are shielded right now, and what the shield
// should say. Pure values in, answer out — no Screen Time types — so the app, the Monitor extension
// and the shield screens all reach the same answer, and it can be unit tested.
//
// Precedence, strongest first:
//   1. A focus session (Deep Work / Think First) is running -> blocked, and nothing can open it.
//   2. An access window is open (earned by thinking first)  -> open.
//   3. Today's budget is used up                            -> blocked.
//   4. A scheduled AI-free period is running                -> blocked.
//   5. Guard mode is on (apps chosen, permission granted)   -> guarded: think first, then open.
struct ShieldInputs: Equatable {
    var now: Date
    var guardActive: Bool
    var budgetUsedUp: Bool
    var scheduleActive: Bool
    var focusSessionEndsAt: Date?
    var accessWindowEndsAt: Date?
}

enum ShieldReason: Equatable {
    case focusSession(until: Date)
    case budgetUsedUp
    case scheduledFocus
    case guarded
}

enum ShieldPolicy {
    /// nil means the apps are open.
    static func reason(for inputs: ShieldInputs) -> ShieldReason? {
        if let end = inputs.focusSessionEndsAt, end > inputs.now { return .focusSession(until: end) }
        if let end = inputs.accessWindowEndsAt, end > inputs.now { return nil }
        if inputs.budgetUsedUp { return .budgetUsedUp }
        if inputs.scheduleActive { return .scheduledFocus }
        if inputs.guardActive { return .guarded }
        return nil
    }
}

// What the shield screen says for each reason. Lives here (not in the shield extension) so the
// wording and "does it offer a way forward" rule can be tested.
struct ShieldCopy: Equatable {
    var title: String
    var subtitle: String
    /// nil hides the button — a running focus session offers no way around it.
    var primaryButton: String?
    var secondaryButton: String

    static func make(for reason: ShieldReason) -> ShieldCopy {
        switch reason {
        case .focusSession(let until):
            return ShieldCopy(
                title: "Focus session in progress",
                subtitle: "AI apps are blocked until \(until.formatted(date: .omitted, time: .shortened)). Stay with it.",
                primaryButton: nil,
                secondaryButton: "OK"
            )
        case .budgetUsedUp:
            return ShieldCopy(
                title: "Today's AI budget is used up",
                subtitle: "If you really need it, open Odin and think it through first.",
                primaryButton: "Think it through",
                secondaryButton: "Not now"
            )
        case .scheduledFocus:
            return ShieldCopy(
                title: "This is your AI-free time",
                subtitle: "Odin is protecting this block of time. If you really need AI, open Odin and think it through first.",
                primaryButton: "Think it through",
                secondaryButton: "Not now"
            )
        case .guarded:
            return ShieldCopy(
                title: "Think first",
                subtitle: "What have you already tried? Open Odin, think it through, then come back.",
                primaryButton: "Think it through",
                secondaryButton: "Not now"
            )
        }
    }
}
