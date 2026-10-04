import Foundation

// Single entry point for "show me the app with something in it" — used by Account's "Load demo
// data" action and onboarding's "Try with demo data" skip. Each store owns its own seedDemoData()
// so this just orchestrates order (badges/journal reminders depend on usage/activity data
// existing first) rather than knowing any store's internals itself.
@MainActor
enum DemoDataSeeder {
    static func seed(
        usageStore: UsageStore,
        activityStore: ActivityStore,
        focusSessionStore: FocusSessionStore,
        xpStore: XPStore,
        journalStore: JournalStore,
        assessmentStore: AssessmentStore,
        profile: UserProfileStore
    ) {
        usageStore.seedDemoData(siteIds: AISiteCatalog.orderedIds)
        activityStore.seedDemoData()
        focusSessionStore.seedDemoData()
        xpStore.seedDemoData()
        assessmentStore.seedDemoData()
        seedJournal(journalStore)

        profile.motivations = [.thinkMore, .focus]
        profile.focusCategories = [.programming, .writing]
        profile.selectedSiteIds = Set(AISiteCatalog.orderedIds.prefix(4))
    }

    private static func seedJournal(_ journalStore: JournalStore) {
        let calendar = Calendar.current
        let entries: [(daysAgo: Int, title: String, body: String, category: JournalCategory)] = [
            (0, "What I learned from debugging", "Fixed a race condition in the focus timer by moving state updates onto the main actor. Actor isolation bugs often hide in timer callbacks.", .reflections),
            (1, "Figured out the streak logic myself", "Refactored the streak calculation without looking anything up. Writing out the truth table first made the one-day-gap and two-day-gap cases obvious.", .challenges),
            (3, "Thinking about layout from first principles", "Debugged a SwiftUI layout issue by reasoning through the view hierarchy instead of trial-and-error. Flexible children force their siblings to expand too.", .reflections),
        ]
        for entry in entries {
            guard let date = calendar.date(byAdding: .day, value: -entry.daysAgo, to: Date()) else { continue }
            let day = UsageStore.dayKey(for: date, calendar: calendar)
            journalStore.add(title: entry.title, body: entry.body, category: entry.category, day: day, createdAt: date)
        }
    }
}
