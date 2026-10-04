import Foundation

// Cumulative-XP thresholds, same "thresholds array" pattern as BadgeCatalog's streak/liters
// series — level N is reached once totalXP hits thresholds[N-1]. Early levels come quickly (a
// single engaged day of quests + puzzle + a log or two clears level 1) so new users see progress
// fast; later ones take sustained real effort.
enum LevelCatalog {
    private static let titles = [
        "Novice",
        "Apprentice Thinker",
        "Independent Thinker",
        "Sharp Thinker",
        "Deep Thinker",
        "Master Thinker",
        "Sage",
    ]

    private static let thresholds: [Int] = [50, 150, 350, 650, 1100, 1750, 2700, 4000, 5800, 8200]

    static func level(for xp: Int) -> Int {
        thresholds.lastIndex { xp >= $0 }.map { $0 + 1 } ?? 0
    }

    static func title(for level: Int) -> String {
        titles[max(0, min(level, titles.count - 1))]
    }

    /// Cumulative XP required to reach `level`. Levels beyond the defined table keep growing at
    /// the same gap as the last defined step, so the curve never flattens out entirely.
    static func thresholdXP(for level: Int) -> Int {
        guard level > 0 else { return 0 }
        let index = level - 1
        if index < thresholds.count {
            return thresholds[index]
        }
        let lastGap = thresholds[thresholds.count - 1] - thresholds[thresholds.count - 2]
        return thresholds[thresholds.count - 1] + lastGap * (index - thresholds.count + 1)
    }
}
