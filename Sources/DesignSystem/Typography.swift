import SwiftUI

// A deliberate, small scale instead of the many ad hoc `.system(size: N)` calls scattered across
// views before this redesign — that inconsistency was a big part of why the app read as
// assembled rather than designed. Six roles, each used for one job:
//   heroNumber  — the one big number a screen leads with (a ring's center, a countdown)
//   screenTitle — "Progress", "Settings", "Think first."
//   headline    — card/section headers, button labels
//   body        — primary reading text
//   caption     — secondary/supporting text
//   label       — small stat labels ("AI usage", "Independent thinking")
extension Font {
    static var heroNumber: Font { .system(size: 52, weight: .bold, design: .rounded) }
    // .heavy, not .bold — the reference's titles read noticeably weightier than standard bold.
    static var screenTitle: Font { .system(size: 26, weight: .heavy) }
    static var headline: Font { .system(size: 16, weight: .semibold) }
    static var appBody: Font { .system(size: 14, weight: .regular) }
    static var appCaption: Font { .system(size: 12, weight: .regular) }
    static var statLabel: Font { .system(size: 12, weight: .semibold) }

    // Kept for the handful of places still using the pre-redesign metric scale until they're
    // migrated — see AppBreakdownCard, CategoryHeatmapCard, etc.
    static var metricMedium: Font { .system(size: 22, weight: .bold, design: .rounded) }
}
