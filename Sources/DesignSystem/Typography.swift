import SwiftUI

// A deliberate, small scale instead of ad hoc font sizes scattered across views. Six roles, each
// used for one job:
//   heroNumber  — the one big number a screen leads with (a ring's center, a countdown)
//   screenTitle — "Progress", "Settings", "Think first."
//   headline    — card/section headers, button labels
//   body        — primary reading text
//   caption     — secondary/supporting text
//   label       — small stat labels ("AI usage", "Independent thinking")
//
// Everything except heroNumber is built on Apple's text styles, so it grows and shrinks with the
// user's text-size setting (Settings -> Display & Brightness -> Text Size, and Accessibility).
// heroNumber stays a fixed size on purpose: it sits inside rings and fixed-size layouts that
// can't grow without breaking.
extension Font {
    static var heroNumber: Font { .system(size: 52, weight: .bold, design: .rounded) }
    // .heavy, not .bold — the reference's titles read noticeably weightier than standard bold.
    static var screenTitle: Font { .system(.title, weight: .heavy) }
    static var headline: Font { .system(.callout, weight: .semibold) }
    static var appBody: Font { .system(.subheadline) }
    static var appCaption: Font { .system(.caption) }
    static var statLabel: Font { .system(.caption, weight: .semibold) }

    static var metricMedium: Font { .system(.title2, design: .rounded, weight: .bold) }
}

// For the one-off sizes that don't map to a role above (a 13 pt row title, an 11 pt footnote).
// Like the roles, it scales with the user's text size; `.system(size:)` alone never does.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: Self.textStyle(for: size))
        self.weight = weight
        self.design = design
    }

    // Scale along the curve of the text style closest in size, so small text and large text grow
    // at the rates Apple intends for them.
    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<11.5: return .caption2
        case ..<12.5: return .caption
        case ..<13.5: return .footnote
        case ..<15.5: return .subheadline
        case ..<16.5: return .callout
        case ..<18: return .body
        case ..<21: return .title3
        case ..<25: return .title2
        default: return .title
        }
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }
}
