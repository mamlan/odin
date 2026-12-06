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

// The numbers on Profile's Thinking Score card. ThinkingScoreInfoView explains the same ones to
// the user, so change them together:
//
//  Thinking Score  the running score (see ThinkingScore), the same number Home shows; change is
//                  since yesterday.
//
// The rest look at the last 30 days and compare against the 30 before:
//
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
    /// End-of-day scores for the sparkline, oldest first and ending with today; empty until there
    /// are at least two.
    var trend: [Double] = []

    static let windowDays = 30
    static let minimumTrackedDays = 7

    /// - Parameter days: index 0 is today, then yesterday, and so on. 60 entries gives a full
    ///   comparison window; fewer just means less (or no) comparison.
    ///   - scores: the Thinking Score day by day, oldest first, ending today.
    static func compute(
        days: [DayActivity],
        scores: [Int],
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
        metrics.thinkingScore = Measure(
            value: scores.last,
            delta: scores.count >= 2 ? scores[scores.count - 1] - scores[scores.count - 2] : nil
        )
        metrics.reflection = measure(\.reflection)
        metrics.focus = measure(\.focus)
        metrics.aiDependence = measure(\.aiDependence)
        metrics.trend = scores.count >= 2 ? scores.suffix(windowDays).map(Double.init) : []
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
