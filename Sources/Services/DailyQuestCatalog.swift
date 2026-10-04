import Foundation

enum DailyQuestCatalog {
    static let all: [DailyQuestDefinition] = [
        DailyQuestDefinition(id: "solve-puzzle", kind: .solvePuzzle, title: "Solve today's puzzle", xpReward: 10, iconName: "puzzlepiece.fill"),
        DailyQuestDefinition(id: "journal-entry", kind: .journalEntry, title: "Write a journal entry", xpReward: 10, iconName: "book.fill"),
        DailyQuestDefinition(id: "log-manual-work", kind: .logManualWork, title: "Log something you solved without AI", xpReward: 10, iconName: "brain.head.profile"),
        DailyQuestDefinition(id: "stay-under-limit", kind: .stayUnderLimit, title: "Stay under your daily limit", xpReward: 15, iconName: "checkmark.seal.fill"),
        DailyQuestDefinition(id: "complete-focus-session", kind: .completeFocusSession, title: "Complete a focus session", xpReward: 15, iconName: "target"),
    ]

    /// Deterministic, date-seeded pick of 3 of the 5 templates — same reproducible-per-day idea
    /// as PuzzleStore.puzzle(for:calendar:), just shuffling a small pool instead of indexing one.
    static func todaysQuests(for date: Date, calendar: Calendar) -> [DailyQuestDefinition] {
        let epoch = calendar.date(from: DateComponents(year: 2020, month: 1, day: 1)) ?? date
        let daysSinceEpoch = calendar.dateComponents([.day], from: epoch, to: date).day ?? 0

        var indices = Array(0..<all.count)
        var seed = daysSinceEpoch
        for i in stride(from: indices.count - 1, to: 0, by: -1) {
            seed = seed &* 1_103_515_245 &+ 12_345
            let j = abs(seed) % (i + 1)
            indices.swapAt(i, j)
        }
        return indices.prefix(3).map { all[$0] }
    }
}
