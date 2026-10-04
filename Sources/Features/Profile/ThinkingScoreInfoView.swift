import SwiftUI

// Mockup's "Thinking Score — How it's calculated" row. Describes the real formula in
// Services/ThinkingScore.swift, not a marketing gloss — if that formula changes, this copy needs
// to move with it.
struct ThinkingScoreInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 32))
                        .foregroundStyle(AppTheme.accentGreen)
                    Text("Your Thinking Score compares two numbers from today: minutes spent thinking independently, and minutes spent using AI.")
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
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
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

                Text("It resets each day — yesterday's score doesn't carry over, so a rough day doesn't follow you into the next one.")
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
