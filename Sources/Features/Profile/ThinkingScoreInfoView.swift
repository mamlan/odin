import SwiftUI

// "Thinking Score — How it's calculated". Describes the real rules in Services/ThinkingScore.swift
// (the score) and Services/ProfileMetrics.swift (the Profile card), not a marketing gloss — if
// either changes, this copy needs to move with it.
struct ThinkingScoreInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 32))
                        .foregroundStyle(AppTheme.accentGreen)
                    Text("Everyone starts at 70. Your score grows on days when you think for yourself and keep AI use in check.")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                section("A day that counts", bullets: [
                    "Keep AI blocking on: Screen Time allowed, your AI apps chosen and \u{201C}Think first\u{201D} switched on",
                    "Write a journal entry of at least a few words",
                    "Stay within your AI limit: your daily message limit, up to 15 openings",
                    "That earns 1 point",
                ])

                section("Boosts", bullets: [
                    "Solving a puzzle adds 0.5",
                    "Finishing a reading passage and its questions adds 0.5",
                    "Each counts once a day, and only on a day that counts",
                ])

                section("Going over your limit", bullets: [
                    "One day over earns nothing, but costs nothing",
                    "From the second day in a row, each day over takes off 2 points",
                ])

                section("Harder near the top", bullets: [
                    "Above 85, each point takes 1.5 times as much",
                    "Above 91, each point takes twice as much",
                    "The highest score is 100",
                ])

                VStack(alignment: .leading, spacing: 10) {
                    Text("On your Profile")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Home and Profile show the same score. Profile also shows the change since yesterday. The four measures under it cover the last 30 days:")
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
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Thinking Score")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func section(_ title: String, bullets: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            ForEach(bullets, id: \.self) { bullet($0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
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
