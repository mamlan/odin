import SwiftUI

// "Thinking Score — How it's calculated". Describes the real formulas in Services/ThinkingScore.swift
// (the daily score) and Services/ProfileMetrics.swift (the Profile card), not a marketing gloss —
// if either changes, this copy needs to move with it.
struct ThinkingScoreInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 32))
                        .foregroundStyle(AppTheme.accentGreen)
                    Text("Each day\u{2019}s Thinking Score compares two numbers: minutes spent thinking independently, and minutes spent using AI.")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                VStack(alignment: .leading, spacing: 10) {
                    Text("The formula")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("(independent minutes + 20) ÷ (independent minutes + 20 + AI minutes beyond 5) × 100")
                        .scaledFont(size: 13, weight: .semibold, design: .monospaced)
                        .foregroundStyle(AppTheme.accentGreen)
                    Text("Not a plain ratio — two adjustments keep it from swinging to extremes on a single data point.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Why it doesn't crash to 0")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    bullet("The first 5 minutes of AI use each day are free — a quick consult doesn't count against you at all")
                    bullet("A 20-minute head start is added to your independent side, so the score starts near 100 and only drops once AI use clearly outweighs it")
                    bullet("That head start matters less the more real independent time you log — it's a cushion for early in the day, not a permanent boost")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Text("What raises it")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    bullet("Completing focus sessions without reaching for AI")
                    bullet("Keeping AI use to genuinely necessary moments")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Text("On your Profile")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Home and Profile show the same number: today\u{2019}s score. Profile also shows the change since yesterday and a line of your recent daily scores. The four measures under it cover the last 30 days:")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                    bullet("Reasoning \u{2014} your latest Reasoning Assessment score, and the change since the one before")
                    bullet("Reflection \u{2014} how often you journal. Writing on every other day scores 100")
                    bullet("Focus \u{2014} how close your focus time gets to your daily thinking goal")
                    bullet("AI Dependence \u{2014} the share of your logged time that went to AI. Lower is better")
                    Text("Reflection and Focus count from your first logged day, so you\u{2019}re never marked down for time before you started.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                Text("Each day\u{2019}s score starts fresh \u{2014} a rough day doesn\u{2019}t follow you into the next one.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Thinking Score")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundStyle(AppTheme.accentGreen)
            Text(text)
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }
}

#Preview {
    NavigationStack {
        ThinkingScoreInfoView()
    }
}
