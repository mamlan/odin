import Foundation

// What one calendar day contributed. Built by the Profile screen from the real stores; kept as a
// plain value so the maths below has no dependency on them.
struct DayActivity: Equatable {
    var independentMinutes = 0
    var aiMinutes = 0
    var journaled = false

    var hasUsageData: Bool { independentMinutes > 0 || aiMinutes > 0 }
    var isActive: Bool { hasUsageData || journaled }
}

// The numbers on Profile's Thinking Score card. All of them look at the last 30 days and compare
// against the 30 before (the "↑ 8 this month"). Definitions — ThinkingScoreInfoView explains the
// same ones to the user, so change them together:
//
//  Thinking Score  average of the daily Thinking Score (see ThinkingScore) over days with any
//                  focus or AI time logged. Days with nothing logged are skipped, not scored.
//  Reasoning       composite of the latest Reasoning Assessment; change is vs the one before it.
//  Reflection      how often you journal: journaling on every other day scores 100.
//  Focus           how close focus time gets to your daily thinking goal, averaged over the window.
//  AI Dependence   share of your logged time that went to AI. Lower is better.
//
// Reflection and Focus average over the days since the first logged activity (never fewer than
// `minimumTrackedDays`), so a new user isn't scored against 30 days they weren't here for.
struct ProfileMetrics: Equatable {
    struct Measure: Equatable {
        var value: Int?
        var delta: Int?
    }

    var thinkingScore = Measure()
    var reasoning = Measure()
    var reflection = Measure()
    var focus = Measure()
    var aiDependence = Measure()
    /// Daily scores (oldest first) for the sparkline; empty until there are at least two.
    var trend: [Double] = []

    static let windowDays = 30
    static let minimumTrackedDays = 7

    /// - Parameter days: index 0 is today, then yesterday, and so on. 60 entries gives a full
    ///   comparison window; fewer just means less (or no) comparison.
    static func compute(
        days: [DayActivity],
        goalMinutes: Int,
        latestAssessment: Double?,
        previousAssessment: Double?
    ) -> ProfileMetrics {
        let current = Window(days: days, range: 0..<windowDays, goalMinutes: goalMinutes)
        let previous = Window(days: days, range: windowDays..<(windowDays * 2), goalMinutes: goalMinutes)

        func measure(_ keyPath: KeyPath<Window, Int?>) -> Measure {
            let now = current[keyPath: keyPath]
            let before = previous[keyPath: keyPath]
            let delta: Int? = if let now, let before { now - before } else { nil }
            return Measure(value: now, delta: delta)
        }

        var metrics = ProfileMetrics()
        metrics.thinkingScore = measure(\.score)
        metrics.reflection = measure(\.reflection)
        metrics.focus = measure(\.focus)
        metrics.aiDependence = measure(\.aiDependence)
        metrics.trend = current.dailyScores.count >= 2 ? current.dailyScores : []
        if let latestAssessment {
            metrics.reasoning = Measure(
                value: Int(latestAssessment.rounded()),
                delta: previousAssessment.map { Int(latestAssessment.rounded()) - Int($0.rounded()) }
            )
        }
        return metrics
    }

    private struct Window {
        let slice: [DayActivity]
        let goalMinutes: Int
        // Days from the window's start to its oldest active day, but never below the floor.
        let trackedDays: Int?

        init(days: [DayActivity], range: Range<Int>, goalMinutes: Int) {
            let lower = min(range.lowerBound, days.count)
            let upper = min(range.upperBound, days.count)
            slice = Array(days[lower..<upper])
            self.goalMinutes = max(1, goalMinutes)
            if let oldest = slice.lastIndex(where: \.isActive) {
                trackedDays = max(ProfileMetrics.minimumTrackedDays, oldest + 1)
            } else {
                trackedDays = nil
            }
        }

        // Oldest first, matching how a chart reads left to right.
        var dailyScores: [Double] {
            slice.reversed().filter(\.hasUsageData).map {
                Double(ThinkingScore.calculate(independentMinutes: $0.independentMinutes, aiMinutes: $0.aiMinutes))
            }
        }

        var score: Int? {
            let scores = dailyScores
            guard !scores.isEmpty else { return nil }
            return Int((scores.reduce(0, +) / Double(scores.count)).rounded())
        }

        var reflection: Int? {
            guard let trackedDays else { return nil }
            let journalDays = Double(slice.filter(\.journaled).count)
            return Int(min(100, journalDays / (Double(trackedDays) / 2) * 100).rounded())
        }

        var focus: Int? {
            guard let trackedDays else { return nil }
            let credit = slice.reduce(0.0) { $0 + min(1, Double($1.independentMinutes) / Double(goalMinutes)) }
            return Int((credit / Double(trackedDays) * 100).rounded())
        }

        var aiDependence: Int? {
            let ai = slice.reduce(0) { $0 + $1.aiMinutes }
            let independent = slice.reduce(0) { $0 + $1.independentMinutes }
            guard ai + independent > 0 else { return nil }
            return Int((Double(ai) / Double(ai + independent) * 100).rounded())
        }
    }
}
