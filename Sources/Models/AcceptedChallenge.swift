import Foundation

struct AcceptedChallenge: Codable, Identifiable {
    let definitionId: String
    let startedAt: Date
    // Snapshot of UsageStore.usage.count at accept time — noAIUntilNoon/aiDetoxHours measure
    // "no growth past this" rather than an absolute zero, since a challenge can be accepted
    // mid-day after messages were already sent.
    let baselineMessageCount: Int
    var completedAt: Date?
    var xpAwarded: Int?

    var id: String { definitionId }
}

struct ChallengeProgress {
    let fraction: Double
    let isComplete: Bool
    let failed: Bool
}
