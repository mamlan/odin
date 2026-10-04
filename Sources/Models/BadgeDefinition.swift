import Foundation

struct BadgeDefinition: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    // Paid once, the first time isUnlocked flips true — see BadgeXPStore, which tracks "already
    // paid" so re-evaluating this closure on every appear doesn't re-award it.
    let xpReward: Int
    let progress: @MainActor (BadgeContext) -> Double
    let isUnlocked: @MainActor (BadgeContext) -> Bool
}
