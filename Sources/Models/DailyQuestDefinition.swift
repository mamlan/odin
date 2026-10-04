import Foundation

enum DailyQuestKind {
    case solvePuzzle
    case journalEntry
    case logManualWork
    case stayUnderLimit
    case completeFocusSession
}

struct DailyQuestDefinition: Identifiable {
    let id: String
    let kind: DailyQuestKind
    let title: String
    let xpReward: Int
    let iconName: String
}
