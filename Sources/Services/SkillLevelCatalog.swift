import Foundation

// Same "thresholds array" shape as LevelCatalog, but scaled for a single category's lifetime
// count (ActivityStore.allTimeCount(category:)) rather than total XP, with its own smaller title
// ladder so "Programming: Practitioner" reads as a distinct thing from your overall account level
// ("Deep Thinker") rather than a second copy of the same progression.
enum SkillLevelCatalog {
    private static let titles = ["Beginner", "Learner", "Practitioner", "Skilled", "Expert", "Master"]
    private static let thresholds: [Int] = [1, 3, 7, 15, 30, 50]

    static func level(for count: Int) -> Int {
        thresholds.lastIndex { count >= $0 }.map { $0 + 1 } ?? 0
    }

    static func title(for level: Int) -> String {
        titles[max(0, min(level, titles.count - 1))]
    }

    static func thresholdCount(for level: Int) -> Int {
        guard level > 0 else { return 0 }
        let index = level - 1
        if index < thresholds.count { return thresholds[index] }
        let lastGap = thresholds[thresholds.count - 1] - thresholds[thresholds.count - 2]
        return thresholds[thresholds.count - 1] + lastGap * (index - thresholds.count + 1)
    }
}
