import Foundation

// What the person wants from the AI, asked before the guide's questions. It shapes the question
// they can copy into the AI app and what they're asked afterwards. Listed from the most of the
// thinking left with them to the least.
enum AINeed: String, Codable, CaseIterable, Identifiable {
    case hint
    case explanation
    case check
    case answer

    var id: String { rawValue }

    var label: String {
        switch self {
        case .hint: return "A hint"
        case .explanation: return "An explanation"
        case .check: return "A check of my work"
        case .answer: return "The answer"
        }
    }

    var detail: String {
        switch self {
        case .hint: return "A push in the right direction"
        case .explanation: return "Help understanding the idea"
        case .check: return "Feedback on what I did"
        case .answer: return "I need the finished result"
        }
    }

    /// The closing line of the question copied into the AI app.
    func request(for topic: GuideTopic) -> String {
        switch self {
        case .hint:
            return "Give me one hint for my next step. Don\u{2019}t reveal the answer or do it for me."
        case .explanation:
            return "Explain the idea I\u{2019}m missing, using a different example from mine. Then let me apply it myself."
        case .check:
            // Each task already words the kind of feedback that suits it.
            return topic.request
        case .answer:
            return "First tell me whether my attempt was right. Then give me the answer and show the reasoning, so I can do it myself next time."
        }
    }

    /// What to ask once they're back, matched to the kind of help they went for.
    var learningPrompt: String {
        switch self {
        case .hint: return "What did the hint unlock?"
        case .explanation: return "Explain the idea back in your own words."
        case .check: return "What did the check catch, or confirm?"
        case .answer: return "What would you do yourself next time?"
        }
    }
}
