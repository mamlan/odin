import SwiftUI

// MARK: - 1. Welcome

struct OnboardingWelcomeStep: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            ThinkingGlyph()
                .frame(height: 230)
                .onboardingReveal()

            VStack(spacing: 4) {
                Text("Think better.")
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Use AI intentionally.")
                    .foregroundStyle(AppTheme.accentGreen)
            }
            .font(.system(size: 34, weight: .regular))
            .multilineTextAlignment(.center)
            .padding(.top, 8)
            .onboardingReveal(delay: 0.15)

            Text("Build better thinking habits,\none decision at a time.")
                .font(.system(size: 16))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
                .onboardingReveal(delay: 0.3)

            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
    }
}

// A brain line-glyph inside two slowly turning orbits and a soft breathing glow — the one piece of
// ambient motion in onboarding, and static when Reduce Motion is on.
private struct ThinkingGlyph: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [AppTheme.accentGreen.opacity(0.18), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: 120
                    )
                )
                .scaleEffect(breathe ? 1.08 : 0.94)

            orbit(angle: 28, reverse: false)
            orbit(angle: -28, reverse: true)

            Image(systemName: "brain")
                .font(.system(size: 76, weight: .ultraLight))
                .foregroundStyle(AppTheme.accentGreen)
        }
        .frame(width: 240, height: 230)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 48).repeatForever(autoreverses: false)) { spin = true }
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityHidden(true)
    }

    private func orbit(angle: Double, reverse: Bool) -> some View {
        Ellipse()
            .stroke(AppTheme.accentGreen.opacity(0.28), lineWidth: 1)
            .frame(width: 210, height: 78)
            .rotationEffect(.degrees(angle))
            .rotationEffect(.degrees(spin ? (reverse ? -360 : 360) : 0))
    }
}

// MARK: - 4. Before AI, think.

struct OnboardingThinkFirstStep: View {
    @State private var unusedA = ""
    @State private var unusedB = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Before AI, think.")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("When you open an AI app, Think can ask you to write down what you already think before you get an answer.")
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .onboardingReveal()

            // A demo of the real Think First interaction (ThinkFirstReflectionView), not an
            // interactive form — the fields are static on purpose.
            VStack(alignment: .leading, spacing: 14) {
                field(label: "What are you trying to figure out?", placeholder: "I\u{2019}m trying to understand\u{2026}", limit: 200, text: $unusedA, caret: true)
                field(label: "What do you think the answer might be?", placeholder: "I think\u{2026}", limit: 200, text: $unusedB, caret: false)
            }
            .padding(14)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(OnboardingStyle.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Example: two prompts asking what you are trying to figure out, and what you think the answer might be.")
            .onboardingReveal(delay: 0.2)

            Text("A few seconds of thinking can change how you use AI.")
                .font(.system(size: 14))
                .foregroundStyle(AppTheme.textSecondary)
                .onboardingReveal(delay: 0.4)
        }
    }

    private func field(label: String, placeholder: String, limit: Int, text: Binding<String>, caret: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
            OnboardingTextBox(placeholder: placeholder, text: text, limit: limit, minHeight: 70, isEditable: false, showsCaret: caret)
        }
    }
}

// MARK: - 5. Your thoughts belong somewhere.

struct OnboardingThinkTabStep: View {
    private struct Card: Identifiable {
        let id: String
        let icon: String
        let title: String
        let detail: String
    }

    private let cards = [
        Card(id: "journal", icon: "square.and.pencil", title: "Journal", detail: "Write freely or use a prompt."),
        Card(id: "challenges", icon: "puzzlepiece.extension", title: "Challenges", detail: "Exercise your reasoning."),
        Card(id: "reflect", icon: "clock.arrow.circlepath", title: "Reflect", detail: "Look back at your thinking."),
        Card(id: "explore", icon: "binoculars", title: "Explore", detail: "Learn without immediately asking AI."),
    ]

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(
                title: "Your thoughts belong somewhere.",
                subtitle: "Use Think to journal, reflect, solve problems, explore ideas, and challenge yourself."
            )
            // Two rows that share whatever height the screen has left, so the cards fill the
            // space down to the buttons.
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    cardView(cards[0]).onboardingReveal(delay: 0.1)
                    cardView(cards[1]).onboardingReveal(delay: 0.18)
                }
                HStack(spacing: 12) {
                    cardView(cards[2]).onboardingReveal(delay: 0.26)
                    cardView(cards[3]).onboardingReveal(delay: 0.34)
                }
            }
            .onboardingStretch()
        }
    }

    private func cardView(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: card.icon)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AppTheme.accentGreen)
            Spacer(minLength: 14)
            Text(card.title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            HStack(alignment: .bottom) {
                Text(card.detail)
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.accentGreen.opacity(0.7))
            }
            .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 138, maxHeight: .infinity, alignment: .topLeading)
        .background(AppTheme.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(OnboardingStyle.selectedBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
