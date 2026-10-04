import Foundation

// The single formula behind Home's hero ring and the Progress tab's daily bar chart — those used
// to duplicate the same raw-ratio formula (independent / (independent + AI) * 100, with a
// hardcoded 100 only when AI was exactly zero). That had a hard cliff: the instant any AI use was
// logged, if no independent time had been logged yet today, the score fell straight to 0 — a
// single two-minute consult read identically to a full day of AI dependency. Replaced with two
// adjustments that keep the score continuous and proportionate to real usage:
//
// - freeAIMinutes: a short consult or two doesn't count against you at all. Only AI time beyond
//   this per-day threshold enters the ratio.
// - graceMinutes: a Laplace-smoothing-style pseudo-count added to the independent side, acting
//   as a baseline of goodwill before the day's real numbers are large enough to be stable. A ratio
//   with a near-zero denominator is noisy by nature (classic small-sample problem); this prevents
//   the very first data point of the day from swinging the score to an extreme. Its influence
//   shrinks automatically as real independent minutes accumulate.
enum ThinkingScore {
    static let freeAIMinutes = 5.0
    static let graceMinutes = 20.0

    static func calculate(independentMinutes: Int, aiMinutes: Int) -> Int {
        let effectiveAI = max(0, Double(aiMinutes) - freeAIMinutes)
        let independent = Double(independentMinutes) + graceMinutes
        let total = independent + effectiveAI
        guard total > 0 else { return 100 }
        return Int(((independent / total) * 100).rounded())
    }
}
