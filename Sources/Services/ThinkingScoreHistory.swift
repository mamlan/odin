import Foundation

// Gathers the day-by-day record the Thinking Score is replayed from: journal entries, AI openings
// and the daily limit, and the puzzle and reading boosts.
struct ThinkingScoreHistory {
    /// Consecutive calendar days, oldest first, ending today. Never empty.
    let days: [ScoreDay]
    let scores: [Int]

    init(days: [ScoreDay]) {
        self.days = days.isEmpty ? [ScoreDay()] : days
        scores = ThinkingScore.replay(self.days).map(ThinkingScore.displayed)
    }

    var today: ScoreDay { days[days.count - 1] }
    var wasOverYesterday: Bool { days.count > 1 && days[days.count - 2].isOverLimit }
    var current: Int { scores[scores.count - 1] }

    /// The score at the end of the day that many days back; the starting score before any record.
    func score(daysAgo: Int) -> Int {
        let index = scores.count - 1 - daysAgo
        return index >= 0 ? scores[index] : Int(ThinkingScore.startingScore)
    }
}

extension ThinkingScoreHistory {
    // Bounds the walk back through the calendar if a record carries a nonsense date.
    private static let longestHistory = 3650

    @MainActor
    static func current(
        journalStore: JournalStore,
        usageStore: UsageStore,
        scoreLog: ScoreLogStore,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ThinkingScoreHistory {
        // The thought written during onboarding is part of setting up, so everyone starts level.
        let journaled = Set(journalStore.entries
            .filter { $0.title != JournalEntry.firstThoughtTitle && GuideAnswer.isEnough($0.body) }
            .map(\.day))
        let todayKey = UsageStore.dayKey(for: now, calendar: calendar)
        var recorded = journaled.union(usageStore.history.keys).union(scoreLog.days.keys)
        recorded.insert(todayKey)
        if usageStore.usage.count > 0 { recorded.insert(usageStore.usage.day) }
        let earliest = recorded.min() ?? todayKey

        var days: [ScoreDay] = []
        for offset in 0..<longestHistory {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: now) else { break }
            let key = UsageStore.dayKey(for: date, calendar: calendar)
            if key < earliest { break }
            // Past days keep the limit they were lived under. The first week has none on record
            // (limits are off while measuring), so it uses the current one.
            let recordedLimit = key == todayKey ? 0 : usageStore.history[key]?.baseLimit ?? 0
            let dailyLimit = recordedLimit > 0 ? recordedLimit : usageStore.settings.dailyMessageLimit
            days.append(ScoreDay(
                journaled: journaled.contains(key),
                solvedPuzzle: scoreLog.days[key]?.solvedPuzzle ?? false,
                readPassage: scoreLog.days[key]?.readPassage ?? false,
                aiUses: usageStore.messageCount(forDay: key),
                limit: ThinkingScore.limit(forDailyLimit: dailyLimit),
                blocking: scoreLog.days[key]?.blockingOn ?? false
            ))
        }
        return ThinkingScoreHistory(days: days.reversed())
    }
}
