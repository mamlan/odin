import Foundation

// Same "milestone series generated from a thresholds array" pattern as soccer-training-app's
// BadgeCatalog — extending a series to a new tier is a one-line addition, not a new literal.
// "No overrides this week" (mentioned in the product discussion) isn't here yet — it needs a
// rolling 7-day history UsageStore doesn't keep, only today's DailyUsage plus running counters.
enum BadgeCatalog {
    static let all: [BadgeDefinition] =
        firstTimeBadges
            + streakBadges(daysMilestones: [3, 7, 14, 30, 60, 100, 180, 365])
            + litersSavedBadges(litersMilestones: [1, 5, 10, 25, 50, 100])
            + activityMilestoneBadges

    private static let firstTimeBadges: [BadgeDefinition] = [
        BadgeDefinition(
            id: "first-clean-day",
            title: "First clean day",
            subtitle: "Stay under your limit for a full day",
            iconName: "checkmark.seal.fill",
            xpReward: 15,
            progress: { context in context.usageStore.longestStreak >= 1 ? 1 : 0 },
            isUnlocked: { context in context.usageStore.longestStreak >= 1 }
        ),
        BadgeDefinition(
            id: "below-baseline",
            title: "Below baseline",
            subtitle: "Beat your pre-install daily average",
            iconName: "arrow.down.right.circle.fill",
            xpReward: 15,
            progress: { context in context.usageStore.litersSavedToday > 0 ? 1 : 0 },
            isUnlocked: { context in context.usageStore.litersSavedToday > 0 }
        ),
    ]

    private static func streakBadges(daysMilestones: [Int]) -> [BadgeDefinition] {
        daysMilestones.map { days in
            BadgeDefinition(
                id: "streak-\(days)",
                title: "\(days)-day streak",
                subtitle: "Stay under your limit \(days) days in a row",
                iconName: "flame.fill",
                xpReward: days * 2,
                progress: { context in min(1, Double(context.usageStore.longestStreak) / Double(days)) },
                isUnlocked: { context in context.usageStore.longestStreak >= days }
            )
        }
    }

    private static func litersSavedBadges(litersMilestones: [Int]) -> [BadgeDefinition] {
        litersMilestones.map { liters in
            BadgeDefinition(
                id: "liters-\(liters)",
                title: "\(liters)L saved",
                subtitle: "Save \(liters) liters versus your baseline",
                iconName: "drop.fill",
                xpReward: liters * 3,
                progress: { context in min(1, context.usageStore.totalLitersSaved / Double(liters)) },
                isUnlocked: { context in context.usageStore.totalLitersSaved >= Double(liters) }
            )
        }
    }

    private static let activityMilestoneBadges: [BadgeDefinition] = [
        BadgeDefinition(
            id: "first-ai-free-day",
            title: "First AI-Free Day",
            subtitle: "Send zero AI messages in a full day",
            iconName: "moon.stars.fill",
            xpReward: 15,
            progress: { context in hasAnyZeroMessageDay(context.usageStore) ? 1 : 0 },
            isUnlocked: { context in hasAnyZeroMessageDay(context.usageStore) }
        ),
        BadgeDefinition(
            id: "100-blocks",
            title: "100 Blocks",
            subtitle: "Get blocked from an AI app 100 times",
            iconName: "hand.raised.fill",
            xpReward: 100,
            progress: { context in min(1, Double(context.activityStore.allTimeCount(kind: .blocked)) / 100) },
            isUnlocked: { context in context.activityStore.allTimeCount(kind: .blocked) >= 100 }
        ),
        BadgeDefinition(
            id: "1000-manual-problems",
            title: "1000 Manual Problems",
            subtitle: "Log 1,000 pieces of work done without AI",
            iconName: "brain.head.profile",
            xpReward: 300,
            progress: { context in min(1, Double(context.activityStore.allTimeManualWorkCount()) / 1000) },
            isUnlocked: { context in context.activityStore.allTimeManualWorkCount() >= 1000 }
        ),
        BadgeDefinition(
            id: "weekend-survivor",
            title: "Weekend Survivor",
            subtitle: "Stay under your limit both Saturday and Sunday",
            iconName: "sun.max.fill",
            xpReward: 30,
            progress: { context in hasAnyCleanWeekend(context.usageStore) ? 1 : 0 },
            isUnlocked: { context in hasAnyCleanWeekend(context.usageStore) }
        ),
        BadgeDefinition(
            id: "30-day-detox",
            title: "30 Day Detox",
            subtitle: "Send zero AI messages for 30 days in a row",
            iconName: "leaf.fill",
            xpReward: 150,
            progress: { context in min(1, Double(longestZeroMessageStreak(context.usageStore)) / 30) },
            isUnlocked: { context in longestZeroMessageStreak(context.usageStore) >= 30 }
        ),
        BadgeDefinition(
            id: "beat-chatgpt",
            title: "Beat ChatGPT",
            subtitle: "Log a coding problem you solved yourself",
            iconName: "trophy.fill",
            xpReward: 15,
            progress: { context in context.activityStore.allTimeCount(category: .programming) >= 1 ? 1 : 0 },
            isUnlocked: { context in context.activityStore.allTimeCount(category: .programming) >= 1 }
        ),
        BadgeDefinition(
            id: "self-solver",
            title: "Self Solver",
            subtitle: "Log 10 things you solved without AI",
            iconName: "lightbulb.fill",
            xpReward: 40,
            progress: { context in min(1, Double(context.activityStore.allTimeManualWorkCount()) / 10) },
            isUnlocked: { context in context.activityStore.allTimeManualWorkCount() >= 10 }
        ),
        BadgeDefinition(
            id: "deep-thinker",
            title: "Deep Thinker",
            subtitle: "Complete 10 full focus sessions",
            iconName: "target",
            xpReward: 60,
            progress: { context in min(1, Double(fullyCompletedFocusSessions(context.focusSessionStore)) / 10) },
            isUnlocked: { context in fullyCompletedFocusSessions(context.focusSessionStore) >= 10 }
        ),
        BadgeDefinition(
            id: "no-ai-november",
            title: "No AI November",
            subtitle: "Stay under your limit every day in November",
            iconName: "calendar",
            xpReward: 100,
            progress: { context in hasCleanNovember(context.usageStore) ? 1 : 0 },
            isUnlocked: { context in hasCleanNovember(context.usageStore) }
        ),
    ]

    @MainActor private static func hasAnyZeroMessageDay(_ store: UsageStore) -> Bool {
        store.history.values.contains { $0.count == 0 } || store.usage.count == 0
    }

    @MainActor private static func longestZeroMessageStreak(_ store: UsageStore) -> Int {
        let calendar = Calendar.current
        var longest = 0
        var current = 0
        var cursor = calendar.startOfDay(for: Date())

        // Walks backward from today through everything in history — bounded by how far back
        // history actually goes, not an arbitrary cutoff, since this badge is meant to reward a
        // real all-time streak.
        while true {
            let key = UsageStore.dayKey(for: cursor, calendar: calendar)
            let count = key == store.usage.day ? store.usage.count : store.history[key]?.count
            guard let count else { break }
            if count == 0 {
                current += 1
                longest = max(longest, current)
            } else {
                current = 0
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return longest
    }

    @MainActor private static func hasAnyCleanWeekend(_ store: UsageStore) -> Bool {
        let calendar = Calendar.current
        for (dayKey, record) in store.history {
            guard let date = dayKey.asDate(calendar: calendar), calendar.component(.weekday, from: date) == 7 /* Saturday */ else { continue }
            guard record.count <= record.baseLimit,
                  let sunday = calendar.date(byAdding: .day, value: 1, to: date) else { continue }
            let sundayKey = UsageStore.dayKey(for: sunday, calendar: calendar)
            let sundayClean = sundayKey == store.usage.day
                ? store.usage.count <= store.settings.dailyMessageLimit
                : (store.history[sundayKey].map { $0.count <= $0.baseLimit } ?? false)
            if sundayClean { return true }
        }
        return false
    }

    @MainActor private static func fullyCompletedFocusSessions(_ store: FocusSessionStore) -> Int {
        store.history.filter { $0.wasFullyCompleted }.count
    }

    @MainActor private static func hasCleanNovember(_ store: UsageStore) -> Bool {
        let calendar = Calendar.current
        let novemberDays = store.history.filter { dayKey, _ in
            guard let date = dayKey.asDate(calendar: calendar) else { return false }
            return calendar.component(.month, from: date) == 11
        }
        guard !novemberDays.isEmpty else { return false }
        // Only checks days that were actually recorded — can't require exactly 30 since a user
        // might install partway through the month. Good enough for a milestone badge, not a
        // calendar-accurate audit.
        return novemberDays.values.allSatisfy { $0.count <= $0.baseLimit }
    }
}

private extension String {
    func asDate(calendar: Calendar) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: self)
    }
}
