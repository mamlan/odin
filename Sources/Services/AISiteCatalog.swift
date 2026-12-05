import SwiftUI

// Same site ids as the Chrome extension's lib/sites.js / popup.js SITE_NAMES — keep these in
// sync if either side adds a new site, since nothing enforces that automatically yet.
enum AISiteCatalog {
    private static let displayNames: [String: String] = [
        "chatgpt": "ChatGPT",
        "claude": "Claude",
        "gemini": "Gemini",
        "deepseek": "DeepSeek",
        "perplexity": "Perplexity",
        "copilot": "Microsoft Copilot",
        "meta-ai": "Meta AI",
        "grok": "Grok",
        "poe": "Poe",
        "character-ai": "Character.AI",
        "mistral": "Le Chat",
        // Used when a message is logged without knowing which app it was — the ThinkFirstReflectionView
        // path triggered from the real Screen Time shield, where Apple keeps the shielded app's
        // identity opaque (see PendingReflectionTarget).
        "other": "Other AI app",
    ]

    // Sites with a real logo in the asset catalog (AIIcon-<id>) show it; the rest fall back to a
    // distinct solid color + SF Symbol glyph, as an app-icon-style squircle wherever it's shown
    // (AppBreakdownCard, onboarding). To add a logo: drop an `AIIcon-<id>` image set
    // into Assets.xcassets and add the id to `brandIconIds`.
    private static let accentColors: [String: Color] = [
        "chatgpt": Color(red: 0.09, green: 0.64, blue: 0.55),
        "claude": Color(red: 0.82, green: 0.47, blue: 0.24),
        "gemini": Color(red: 0.29, green: 0.44, blue: 0.92),
        "deepseek": Color(red: 0.20, green: 0.47, blue: 0.83),
        "perplexity": Color(red: 0.42, green: 0.32, blue: 0.85),
        "copilot": Color(red: 0.16, green: 0.58, blue: 0.86),
        "meta-ai": Color(red: 0.24, green: 0.42, blue: 0.93),
        "grok": Color(red: 0.32, green: 0.32, blue: 0.36),
        "poe": Color(red: 0.78, green: 0.24, blue: 0.44),
        "character-ai": Color(red: 0.20, green: 0.63, blue: 0.42),
        "mistral": Color(red: 0.93, green: 0.47, blue: 0.09),
        "other": Color(red: 0.5, green: 0.5, blue: 0.54),
    ]

    private static let icons: [String: String] = [
        "chatgpt": "message.fill",
        "claude": "sparkle",
        "gemini": "sparkles",
        "deepseek": "magnifyingglass",
        "perplexity": "questionmark.circle.fill",
        "copilot": "steeringwheel",
        "meta-ai": "infinity",
        "grok": "bolt.fill",
        "poe": "text.bubble.fill",
        "character-ai": "person.crop.circle.fill",
        "mistral": "wind",
        "other": "questionmark.app.fill",
    ]

    /// Ids that have a logo image set. Monochrome logos are stored white (they sit on a dark badge).
    private static let brandIconIds: Set<String> = ["chatgpt", "claude", "copilot", "deepseek", "gemini", "grok", "perplexity"]

    // Display order for pickers; dictionary iteration order isn't stable.
    static let orderedIds = ["chatgpt", "claude", "gemini", "deepseek", "perplexity", "copilot", "meta-ai", "grok", "poe", "character-ai", "mistral"]

    static func displayName(for siteId: String) -> String {
        displayNames[siteId] ?? siteId
    }

    /// The asset name of the site's logo, or nil if it doesn't have one.
    static func brandImageName(for siteId: String) -> String? {
        brandIconIds.contains(siteId) ? "AIIcon-\(siteId)" : nil
    }

    static func accentColor(for siteId: String) -> Color {
        accentColors[siteId] ?? AppTheme.accentGreen
    }

    static func iconName(for siteId: String) -> String {
        icons[siteId] ?? "app.fill"
    }
}
