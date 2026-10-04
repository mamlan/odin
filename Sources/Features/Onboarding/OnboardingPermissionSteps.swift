import SwiftUI

// Each permission gets its own screen that explains why before the system dialog appears; the
// buttons and the request itself live in OnboardingView so skipping/denying flows the same way.

// MARK: - 9. App monitoring

struct OnboardingScreenTimeStep: View {
    let denied: Bool

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(
                title: "Help protect your focus.",
                subtitle: "To pause AI apps when you choose, Think needs permission to monitor your selected apps."
            )

            // Scales up to fill whatever height the screen has left.
            ShieldIllustration()
                .onboardingStretch()
                .onboardingReveal(delay: 0.15)

            if denied {
                Text("Screen Time access wasn\u{2019}t granted. You can turn it on later in Settings \u{2192} Screen Time, or from the Focus tab.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.accentYellow)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Think only checks whether you\u{2019}ve reached your limit. It never sees what you do inside an app.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ShieldIllustration: View {
    private static let designSize = CGSize(width: 260, height: 300)

    var body: some View {
        GeometryReader { geometry in
            let scale = min(
                1.9,
                max(0.8, min(geometry.size.width / Self.designSize.width, geometry.size.height / Self.designSize.height))
            )
            illustration
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityHidden(true)
    }

    private var illustration: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1.2)
                )
                .frame(width: 190, height: 245)
                .overlay(alignment: .top) {
                    VStack(spacing: 14) {
                        HStack(spacing: 8) {
                            tile(AISiteCatalog.accentColor(for: "claude"))
                            tile(AISiteCatalog.accentColor(for: "gemini"))
                            Spacer()
                            Capsule()
                                .fill(AppTheme.accentGreen.opacity(0.9))
                                .frame(width: 36, height: 21)
                                .overlay(alignment: .trailing) {
                                    Circle().fill(.white).frame(width: 17, height: 17).padding(.trailing, 2)
                                }
                        }
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(0.07))
                            .frame(height: 9)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .frame(height: 9)
                            .padding(.trailing, 40)
                    }
                    .padding(20)
                }
                .padding(.trailing, 36)
                .padding(.bottom, 20)

            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 92, weight: .regular))
                .foregroundStyle(AppTheme.accentGreen, AppTheme.background)
                .shadow(color: AppTheme.accentGreen.opacity(0.35), radius: 16)
        }
        .frame(width: Self.designSize.width, height: Self.designSize.height)
    }

    private func tile(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(color.opacity(0.55))
            .frame(width: 28, height: 28)
    }
}

// MARK: - 10. Notifications

struct OnboardingNotificationsStep: View {
    @Environment(\.onboardingContentHeight) private var contentHeight

    var body: some View {
        // The bell sits in the middle of the full content area (not just the space under the
        // title), with the title pinned above it.
        ZStack(alignment: .top) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                    .frame(width: 250, height: 250)
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    .frame(width: 180, height: 180)
                Image(systemName: "bell")
                    .font(.system(size: 64, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(AppTheme.accentGreen)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Text("1")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppTheme.onAccentGreen)
                            )
                            .offset(x: 11, y: -9)
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onboardingReveal(delay: 0.15)
            .accessibilityHidden(true)

            OnboardingTitle(
                title: "Want a reminder?",
                subtitle: "A gentle nudge to journal in the morning and reflect in the evening. You can change or turn these off anytime."
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: max(contentHeight, 460))
    }
}

// MARK: - 11 & 12. First thinking exercise

// Both writing screens share this layout: a prompt card (icon + question) over a large input.
// Nothing is awarded or evaluated here — the point is simply to form a thought before anything
// is given back.
struct OnboardingPromptStep: View {
    let title: String
    let subtitle: String
    let icon: String
    let question: String
    let placeholder: String
    let minimumLength: Int
    @Binding var text: String

    @FocusState private var focused: Bool

    private var remaining: Int {
        max(0, minimumLength - text.trimmingCharacters(in: .whitespacesAndNewlines).count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            OnboardingTitle(title: title, subtitle: subtitle)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    OnboardingIconTile(systemName: icon, isSelected: true, size: 38)
                    Text(question)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                OnboardingTextBox(placeholder: placeholder, text: $text, limit: 500, minHeight: 180, focus: $focused)
                HStack(spacing: 6) {
                    Image(systemName: remaining == 0 ? "checkmark.circle" : "circle.dashed")
                        .font(.system(size: 12))
                    Text(remaining == 0 ? "Ready to continue" : "At least \(minimumLength) characters \u{2014} \(remaining) to go")
                        .font(.system(size: 12))
                }
                .foregroundStyle(remaining == 0 ? AppTheme.accentGreen : AppTheme.textTertiary)
                .animation(.easeOut(duration: 0.15), value: remaining == 0)
            }
            .padding(14)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(OnboardingStyle.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .task {
            try? await Task.sleep(for: .milliseconds(450))
            focused = true
        }
    }
}

// MARK: - 13. Completion

struct OnboardingCompletionStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 20)

            ZStack {
                Circle()
                    .stroke(AppTheme.accentGreen.opacity(0.16), lineWidth: 1)
                    .frame(width: 140, height: 140)
                Circle()
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(AppTheme.accentGreen, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 112, height: 112)
                Image(systemName: "checkmark")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .opacity(drawn ? 1 : 0)
                    .scaleEffect(drawn ? 1 : 0.85)
            }
            .sensoryFeedback(.success, trigger: drawn)
            .accessibilityHidden(true)

            Text("You just did something important.")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .onboardingReveal(delay: 0.25)

            Text("You formed your own thought before asking for an answer.")
                .font(.system(size: 15))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .onboardingReveal(delay: 0.35)

            HStack(spacing: 12) {
                OnboardingIconTile(systemName: "chart.line.uptrend.xyaxis", isSelected: true, size: 34)
                Text("That\u{2019}s the first step to stronger, independent thinking.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(OnboardingStyle.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.top, 6)
            .onboardingReveal(delay: 0.5)

            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            if reduceMotion {
                drawn = true
            } else {
                withAnimation(.easeOut(duration: 0.9).delay(0.15)) { drawn = true }
            }
        }
    }
}

// MARK: - 15. You're all set

struct OnboardingFinalStep: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        let done: Bool
    }

    let items: [Item]

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 12)

            Circle()
                .stroke(AppTheme.accentGreen.opacity(0.22), lineWidth: 1)
                .frame(width: 84, height: 84)
                .overlay(
                    Image(systemName: "leaf")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(AppTheme.accentGreen)
                )
                .accessibilityHidden(true)
                .onboardingReveal()

            VStack(spacing: 8) {
                Text("You\u{2019}re all set!")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Small changes lead to big improvements.")
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .onboardingReveal(delay: 0.12)

            VStack(alignment: .leading, spacing: 14) {
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        Image(systemName: item.done ? "checkmark.circle" : "circle")
                            .font(.system(size: 17, weight: .light))
                            .foregroundStyle(item.done ? AppTheme.accentGreen : Color.white.opacity(0.22))
                        Text(item.title)
                            .font(.system(size: 14))
                            .foregroundStyle(item.done ? AppTheme.textPrimary : AppTheme.textTertiary)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(item.done ? "Done" : "Skipped")
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .onboardingReveal(delay: 0.25)

            tabLegend
                .padding(.top, 6)
                .onboardingReveal(delay: 0.4)

            Spacer(minLength: 12)
        }
        .frame(maxWidth: .infinity)
    }

    // The three places the app is organized around, so the tab bar means something on arrival.
    private var tabLegend: some View {
        HStack(alignment: .top, spacing: 0) {
            legendItem(icon: "house", name: "Home", detail: "Your Thinking Score and progress")
            legendItem(icon: "target", name: "Focus", detail: "Pause AI apps, start sessions")
            legendItem(icon: "lightbulb", name: "Think", detail: "Journal, challenges, practice")
        }
        .padding(.vertical, 14)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(OnboardingStyle.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func legendItem(icon: String, name: String, detail: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(AppTheme.accentGreen)
            Text(name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(detail)
                .font(.system(size: 10.5))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
    }
}
