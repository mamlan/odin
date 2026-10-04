import Foundation

// Tracks only which of today's quests have already paid out XP — completion itself is derived
// live from the other stores each time checkForCompletions runs, not stored here, so a quest's
// checkmark always reflects real current state rather than a stale flag.
@MainActor
final class DailyQuestStore: ObservableObject {
    @Published private(set) var paidQuestIds: Set<String> = []
    @Published private(set) var paidDay: String = ""

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let paidIdsKey = "rethink.dailyQuests.paidIds"
    private static let paidDayKey = "rethink.dailyQuests.paidDay"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar

        let today = UsageStore.dayKey(for: Date(), calendar: calendar)
        let storedDay = defaults.string(forKey: Self.paidDayKey) ?? ""
        if storedDay == today {
            paidQuestIds = Set(defaults.stringArray(forKey: Self.paidIdsKey) ?? [])
        }
        paidDay = today
    }

    var todaysQuests: [DailyQuestDefinition] {
        DailyQuestCatalog.todaysQuests(for: Date(), calendar: calendar)
    }

    func isPaid(_ definition: DailyQuestDefinition) -> Bool {
        paidQuestIds.contains(definition.id)
    }

    /// Evaluates today's 3 quests against live state and awards XP for any newly-completed one
    /// exactly once. Call from Home's onAppear — same view-driven, idempotent pattern as
    /// ChallengeStore.checkForCompletions and UsageStore.refreshForNewDayIfNeeded.
    func checkForCompletions(
        usageStore: UsageStore,
        puzzleStore: PuzzleStore,
        journalStore: JournalStore,
        activityStore: ActivityStore,
        focusSessionStore: FocusSessionStore,
        xpStore: XPStore
    ) {
        let today = UsageStore.dayKey(for: Date(), calendar: calendar)
        if paidDay != today {
            paidQuestIds = []
            paidDay = today
        }

        for quest in todaysQuests {
            guard !paidQuestIds.contains(quest.id) else { continue }
            let done = isComplete(
                quest,
                today: today,
                usageStore: usageStore,
                puzzleStore: puzzleStore,
                journalStore: journalStore,
                activityStore: activityStore,
                focusSessionStore: focusSessionStore
            )
            guard done else { continue }
            paidQuestIds.insert(quest.id)
            xpStore.award(quest.xpReward, reason: quest.title)
        }
        persist()
    }

    private func isComplete(
        _ quest: DailyQuestDefinition,
        today: String,
        usageStore: UsageStore,
        puzzleStore: PuzzleStore,
        journalStore: JournalStore,
        activityStore: ActivityStore,
        focusSessionStore: FocusSessionStore
    ) -> Bool {
        switch quest.kind {
        case .solvePuzzle:
            return puzzleStore.solvedToday
        case .journalEntry:
            return journalStore.hasEntry(forDay: today)
        case .logManualWork:
            return activityStore.manualWorkCount(forLastDays: 1) >= 1
        case .stayUnderLimit:
            // Requires some recorded usage so an untouched day (noData) doesn't pay out for
            // nothing — this quest rewards staying clean, not simply not opening the app.
            return usageStore.usage.count > 0 && usageStore.status(forDay: today) == .underLimit
        case .completeFocusSession:
            return focusSessionStore.history.contains {
                UsageStore.dayKey(for: $0.completedAt, calendar: calendar) == today
            }
        }
    }

    private func persist() {
        defaults.set(Array(paidQuestIds), forKey: Self.paidIdsKey)
        defaults.set(paidDay, forKey: Self.paidDayKey)
    }
}
