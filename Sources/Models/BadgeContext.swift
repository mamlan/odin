import Foundation

// Badges originally only needed UsageStore; the new activity/focus-session achievements need
// cross-store data (lifetime blocks, manual solves, completed focus sessions), so badge closures
// take this bundle instead of UsageStore directly.
@MainActor
struct BadgeContext {
    let usageStore: UsageStore
    let activityStore: ActivityStore
    let focusSessionStore: FocusSessionStore
}
