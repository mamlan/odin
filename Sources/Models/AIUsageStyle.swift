import Foundation

// Answers to onboarding's "How do you usually use AI?" — descriptive, not judgmental: the point is
// to understand behavior so future prompts can fit it, not to grade it.
enum AIUsageStyle: String, CaseIterable, Codable, Identifiable {
    case answers = "Get answers quickly"
    case learn = "Learn & understand"
    case speed = "Work faster"
    case brainstorm = "Brainstorm"
    case everything = "A little of everything"

    var id: String { rawValue }

    var quote: String? {
        switch self {
        case .answers: return "I usually ask AI before trying myself."
        case .learn: return "I use AI to explain things to me."
        case .speed: return "I use AI to get things done."
        case .brainstorm: return "I use AI to develop my own ideas."
        case .everything: return nil
        }
    }

    var iconName: String {
        switch self {
        case .answers: return "bolt"
        case .learn: return "book"
        case .speed: return "timer"
        case .brainstorm: return "lightbulb"
        case .everything: return "square.grid.2x2"
        }
    }
}
