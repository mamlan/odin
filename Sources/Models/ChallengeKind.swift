import Foundation

enum ChallengeKind: Codable, Equatable {
    case noAIUntilNoon
    case aiDetoxHours(Int)
    case weekendClean
    case manualSolves(count: Int)
    case writeWithoutAI
}
