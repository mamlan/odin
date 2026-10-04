import SwiftUI

// Shared building blocks for the onboarding screens, matching the supplied mockups: charcoal rows
// with a hairline border, green reserved for selected/active/primary, thin line icons, and quiet
// motion only.

enum OnboardingStyle {
    static let hairline = Color.white.opacity(0.09)
    static let rowRadius: CGFloat = 14
    static let selectedBorder = AppTheme.accentGreen.opacity(0.75)
}

// MARK: Fill-the-screen layout

// How tall the scrolling content area is (screen minus top bar, button area and padding), supplied
// by OnboardingView so each step can stretch to the bottom of the screen.
private struct OnboardingContentHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var onboardingContentHeight: CGFloat {
        get { self[OnboardingContentHeightKey.self] }
        set { self[OnboardingContentHeightKey.self] = newValue }
    }
}

private struct OnboardingStretchKey: LayoutValueKey {
    static let defaultValue = false
}

extension View {
    /// Marks the child that should absorb a screen's leftover height (the option list, the card
    /// grid, the illustration). Everything else keeps its natural size.
    func onboardingStretch() -> some View {
        layoutValue(key: OnboardingStretchKey.self, value: true)
    }
}

// Vertical stack that is at least `minHeight` tall and hands the spare height to the children
// marked `.onboardingStretch()`. If the content is already taller than `minHeight` (small phones,
// large text) nothing stretches and the screen scrolls as usual.
private struct OnboardingColumn: Layout {
    var minHeight: CGFloat
    var spacing: CGFloat

    private func idealHeights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    }

    private func naturalHeight(_ heights: [CGFloat]) -> CGFloat {
        heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let natural = naturalHeight(idealHeights(subviews, width: width))
        return CGSize(width: width, height: max(minHeight, natural))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var heights = idealHeights(subviews, width: bounds.width)
        let stretchIndexes = subviews.indices.filter { subviews[$0][OnboardingStretchKey.self] }
        let spare = max(0, bounds.height - naturalHeight(heights))
        if !stretchIndexes.isEmpty {
            for index in stretchIndexes { heights[index] += spare / CGFloat(stretchIndexes.count) }
        }

        var y = bounds.minY
        for index in subviews.indices {
            subviews[index].place(
                at: CGPoint(x: bounds.minX, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: heights[index])
            )
            y += heights[index] + spacing
        }
    }
}

struct OnboardingScreen<Content: View>: View {
    @Environment(\.onboardingContentHeight) private var contentHeight
    var spacing: CGFloat = 22
    @ViewBuilder var content: () -> Content

    var body: some View {
        OnboardingColumn(minHeight: contentHeight, spacing: spacing) {
            content()
        }
    }
}

struct OnboardingTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// Small outlined square holding a line icon — the leading element on selection rows.
struct OnboardingIconTile: View {
    let systemName: String
    var isSelected = false
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .stroke(isSelected ? AppTheme.accentGreen.opacity(0.45) : OnboardingStyle.hairline, lineWidth: 1)
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemName)
                    .font(.system(size: size * 0.45, weight: .light))
                    .foregroundStyle(isSelected ? AppTheme.accentGreen : AppTheme.textSecondary)
            )
    }
}

struct OnboardingCheckmark: View {
    let isSelected: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? AppTheme.accentGreen : Color.clear)
            Circle()
                .stroke(isSelected ? Color.clear : Color.white.opacity(0.22), lineWidth: 1.2)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.onAccentGreen)
            }
        }
        .frame(width: 22, height: 22)
        .animation(.easeOut(duration: 0.15), value: isSelected)
    }
}

// One selectable row — icon/tile on the left, title (+ optional quote line), check on the right.
struct OnboardingOptionRow<Leading: View>: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: subtitle == nil ? .regular : .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                OnboardingCheckmark(isSelected: isSelected)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, subtitle == nil ? 11 : 13)
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
            .background(isSelected ? AppTheme.surfaceGreenTinted : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous)
                    .stroke(isSelected ? OnboardingStyle.selectedBorder : OnboardingStyle.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct OnboardingPrimaryButton: View {
    let title: String
    var showsArrow = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                if showsArrow {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                }
            }
            .foregroundStyle(isEnabled ? AppTheme.onAccentGreen : AppTheme.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isEnabled ? AppTheme.accentGreen : AppTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .animation(.easeOut(duration: 0.18), value: isEnabled)
    }
}

struct OnboardingSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(OnboardingStyle.hairline, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// Overall progress, grouped into a handful of dots rather than one per screen — the active group is
// a longer green capsule, the rest are quiet gray.
struct OnboardingProgressDots: View {
    let current: Int
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? AppTheme.accentGreen : Color.white.opacity(index < current ? 0.35 : 0.16))
                    .frame(width: index == current ? 16 : 5, height: 5)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: current)
        .accessibilityHidden(true)
    }
}

// The dark inset box used for every piece of writing in onboarding: placeholder, live character
// count, and a hard limit. `isEditable: false` renders the same box as a static demo.
struct OnboardingTextBox: View {
    let placeholder: String
    @Binding var text: String
    let limit: Int
    var minHeight: CGFloat = 96
    var isEditable = true
    var showsCaret = false
    var focus: FocusState<Bool>.Binding?

    var body: some View {
        ZStack(alignment: .topLeading) {
            if isEditable {
                editor
            } else {
                Color.clear
            }

            if text.isEmpty {
                HStack(alignment: .top, spacing: 2) {
                    if showsCaret { BlinkingCaret() }
                    Text(placeholder)
                        .font(.system(size: 14))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .padding(.horizontal, isEditable ? 13 : 12)
                .padding(.top, isEditable ? 16 : 12)
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .overlay(alignment: .bottomTrailing) {
            Text("\(text.count)/\(limit)")
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textTertiary)
                .padding(.trailing, 12)
                .padding(.bottom, 8)
        }
        .background(Color.black.opacity(0.55))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(OnboardingStyle.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var editor: some View {
        let base = TextEditor(text: $text)
            .scrollContentBackground(.hidden)
            .font(.system(size: 14))
            .foregroundStyle(AppTheme.textPrimary)
            .tint(AppTheme.accentGreen)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 22)
            .onChange(of: text) { _, newValue in
                if newValue.count > limit { text = String(newValue.prefix(limit)) }
            }
        if let focus {
            base.focused(focus)
        } else {
            base
        }
    }
}

private struct BlinkingCaret: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = true

    var body: some View {
        Rectangle()
            .fill(AppTheme.accentGreen)
            .frame(width: 1.5, height: 15)
            .opacity(visible ? 1 : 0.1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { visible = false }
            }
    }
}

// Fades + lifts content in once, optionally staggered — the only entrance motion onboarding uses.
struct OnboardingReveal: ViewModifier {
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear {
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(.easeOut(duration: 0.45).delay(delay)) { shown = true }
                }
            }
    }
}

extension View {
    func onboardingReveal(delay: Double = 0) -> some View {
        modifier(OnboardingReveal(delay: delay))
    }
}
