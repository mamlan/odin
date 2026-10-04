import Foundation

struct JournalPrompt: Identifiable {
    let id: String
    let icon: String
    let question: String
    let description: String
    let category: JournalCategory
}

// The 5 structured prompts offered from "New Entry." Picking any one of them starts the same
// guided walkthrough (JournalGuidedFlowView) from step 1 — they're an entry point into one
// combined reflection, not 5 independent mini-flows.
enum JournalPromptCatalog {
    static let all: [JournalPrompt] = [
        JournalPrompt(
            id: "learned",
            icon: "lightbulb.fill",
            question: "What did I learn today?",
            description: "Write a few sentences about something you learned, figured out, or saw differently today.",
            category: .reflections
        ),
        JournalPrompt(
            id: "challenged",
            icon: "flame.fill",
            question: "What challenged me?",
            description: "Describe something that was hard today, and how you worked through it.",
            category: .challenges
        ),
        JournalPrompt(
            id: "figuredOut",
            icon: "checkmark.seal.fill",
            question: "What did I figure out myself?",
            description: "Write about something you solved without reaching for AI.",
            category: .challenges
        ),
        JournalPrompt(
            id: "uncertain",
            icon: "questionmark.circle.fill",
            question: "What am I uncertain about?",
            description: "Name something you're still unsure of — naming it is the first step to resolving it.",
            category: .reflections
        ),
        JournalPrompt(
            id: "whyAI",
            icon: "sparkles",
            question: "Why did I use AI today?",
            description: "Be honest about what you reached for AI to do, and whether you could have tried it yourself first.",
            category: .notes
        ),
    ]
}
