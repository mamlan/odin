import Foundation

// The Thinking Score. Everyone starts at 70, and it moves one calendar day at a time:
//
//  - A day counts when the person journals AND keeps their AI openings within the day's limit
//    (their own daily limit, but never more than `limitCap`). A day that counts adds 1 point, and
//    solving a puzzle or finishing a reading passage that day adds 0.5 each. Neither boost does
//    anything on a day that doesn't count.
//  - Blocking has to be on that day (Screen Time allowed, AI apps chosen, "Think first" switched
//    on). Odin only counts the AI openings it sees, so a day without blocking earns nothing.
//  - One day over the limit just earns nothing. From the second day in a row, each costs 2 points.
//  - Points get harder to earn near the top: above 85 they take 1.5 times as much, above 91 twice
//    as much. Losses are never scaled.
//
// The score is always replayed from the day-by-day record rather than stored, so a day that stops
// counting (more AI use after journaling) takes its points back with it.
// ThinkingScoreInfoView explains the same rules to the user — change them together.

/// What one calendar day contributed.
struct ScoreDay: Equatable {
    var journaled = false
    var solvedPuzzle = false
    var readPassage = false
    var aiUses = 0
    var limit = ThinkingScore.limitCap
    /// Odin was set up to block AI apps that day. Without it the openings can't be trusted.
    var blocking = true

    var isOverLimit: Bool { aiUses > limit }
    var counts: Bool { journaled && blocking && !isOverLimit }

    var points: Double {
        guard counts else { return 0 }
        return ThinkingScore.dayPoints
            + (solvedPuzzle ? ThinkingScore.puzzlePoints : 0)
            + (readPassage ? ThinkingScore.readingPoints : 0)
    }
}

enum ThinkingScore {
    static let startingScore = 70.0
    static let maximum = 100.0
    static let dayPoints = 1.0
    static let puzzlePoints = 0.5
    static let readingPoints = 0.5
    static let overLimitPenalty = 2.0
    static let limitCap = 15

    static let harderAbove = 85.0
    static let harderCost = 1.5
    static let hardestAbove = 91.0
    static let hardestCost = 2.0

    static func limit(forDailyLimit dailyLimit: Int) -> Int {
        max(1, min(dailyLimit, limitCap))
    }

    /// Adds earned points, charging each band its own price, so a gain that crosses 85 or 91 is
    /// only made harder for the part above the line.
    static func adding(_ points: Double, to score: Double) -> Double {
        var score = score
        var remaining = points
        while remaining > 0, score < maximum {
            let cost: Double
            let ceiling: Double
            if score < harderAbove {
                (cost, ceiling) = (1, harderAbove)
            } else if score < hardestAbove {
                (cost, ceiling) = (harderCost, hardestAbove)
            } else {
                (cost, ceiling) = (hardestCost, maximum)
            }
            let needed = (ceiling - score) * cost
            if remaining < needed {
                score += remaining / cost
                remaining = 0
            } else {
                score = ceiling
                remaining -= needed
            }
        }
        return score
    }

    /// The score at the end of each day. `days` must be consecutive calendar days, oldest first.
    static func replay(_ days: [ScoreDay]) -> [Double] {
        var score = startingScore
        var previousWasOver = false
        return days.map { day in
            if day.isOverLimit {
                if previousWasOver { score = max(0, score - overLimitPenalty) }
            } else {
                score = adding(day.points, to: score)
            }
            previousWasOver = day.isOverLimit
            return score
        }
    }

    /// The whole number shown. Rounded down, so a point appears only once it's fully earned.
    static func displayed(_ score: Double) -> Int {
        Int((score + 0.000_001).rounded(.down))
    }
}
