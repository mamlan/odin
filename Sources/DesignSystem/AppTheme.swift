import SwiftUI

// Redesigned against a reference mockup the product owner supplied: near-black chrome, a
// brighter spring-green (not the old olive-green) used sparingly, and cards barely distinguished
// from the background rather than boxed in visible borders. Same "neutral chrome, green as a
// rare accent" philosophy as before — just tuned to read as calmer and more considered rather
// than gamified-bright everywhere.
enum AppTheme {
    static let background = Color(red: 0.031, green: 0.031, blue: 0.035)
    static let surface = Color(red: 0.067, green: 0.067, blue: 0.075)
    static let surfaceElevated = Color(red: 0.094, green: 0.094, blue: 0.102)

    // Reserved for cards that represent an achievement/reward — badges, streak cards, claim
    // buttons. Not used for structural chrome (nav bars, tab tracks, screen background).
    static let surfaceGreenTinted = Color(red: 0.078, green: 0.122, blue: 0.094)
    static let borderGreenTinted = Color(red: 0.114, green: 0.169, blue: 0.129)

    static let accentGreen = Color(red: 0.133, green: 0.851, blue: 0.478)
    static let accentGreenDim = Color(red: 0.086, green: 0.196, blue: 0.129)
    static let onAccentGreen = Color(red: 0.024, green: 0.067, blue: 0.043)

    // Contribution-calendar day states only (over limit but covered by an override / over limit
    // outright) — not used as general-purpose semantic colors elsewhere.
    static let accentYellow = Color(red: 0.859, green: 0.678, blue: 0.259)
    static let accentRed = Color(red: 0.867, green: 0.361, blue: 0.361)

    // Full-opacity white, not a dimmed one — part of what read as "soft" rather than "crisp"
    // against the reference was primary text sitting at 95% white instead of pure white.
    static let textPrimary = Color.white
    // Contrast against `background`: secondary ~8.5:1, tertiary ~5.3:1 — both above the 4.5:1 that
    // small text needs to stay readable. (Tertiary used to be 0.32 white, about 2.8:1.)
    static let textSecondary = Color.white.opacity(0.65)
    static let textTertiary = Color.white.opacity(0.50)

    // Much lower than before (was 0.08) — cards should read as barely-there separation, not a
    // drawn box. Anything that needs a visibly bounded edge (the ring track, a divider) picks its
    // own stronger value rather than reusing this.
    static let border = Color.white.opacity(0.05)
}
