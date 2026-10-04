import Foundation

struct ChallengeDefinition: Identifiable {
    let id: String
    let title: String
    let detail: String
    let xpReward: Int
    let kind: ChallengeKind
}

enum ChallengeCatalog {
    static let all: [ChallengeDefinition] = [
        ChallengeDefinition(
            id: "no-ai-until-noon",
            title: "No AI Until Noon",
            detail: "Don't send a single AI message before 12 PM today.",
            xpReward: 20,
            kind: .noAIUntilNoon
        ),
        ChallengeDefinition(
            id: "24-hour-detox",
            title: "24 Hour AI Detox",
            detail: "Go a full 24 hours without sending an AI message.",
            xpReward: 60,
            kind: .aiDetoxHours(24)
        ),
        ChallengeDefinition(
            id: "weekend-challenge",
            title: "Weekend Challenge",
            detail: "Stay under your limit both Saturday and Sunday.",
            xpReward: 50,
            kind: .weekendClean
        ),
        ChallengeDefinition(
            id: "solve-5-manually",
            title: "Solve 5 Coding Problems Manually",
            detail: "Log 5 coding problems you solved without AI.",
            xpReward: 40,
            kind: .manualSolves(count: 5)
        ),
        ChallengeDefinition(
            id: "essay-without-ai",
            title: "Write One Essay Without AI",
            detail: "Log a piece of writing you completed without AI.",
            xpReward: 30,
            kind: .writeWithoutAI
        ),
    ]

    static func definition(id: String) -> ChallengeDefinition? {
        all.first { $0.id == id }
    }
}
