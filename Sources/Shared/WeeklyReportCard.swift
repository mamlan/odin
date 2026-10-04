import SwiftUI

struct WeeklyReportCard: View {
    let usageStore: UsageStore
    let activityStore: ActivityStore

    private var thisWeek: Int { usageStore.totalMessages(forLastDays: 7) }
    private var lastWeek: Int { usageStore.totalMessages(forLastDays: 7, offsetDays: 7) }
    private var manualSolvesThisWeek: Int { activityStore.manualWorkCount(forLastDays: 7) }

    private var percentChange: Int {
        guard lastWeek > 0 else { return thisWeek > 0 ? 0 : 100 }
        return Int(((Double(lastWeek - thisWeek) / Double(lastWeek)) * 100).rounded())
    }

    // Illustrative estimate, not a measured quantity — weighted mostly off the drop in AI usage,
    // with a small bump for logged manual work. There's no real "learning" metric to compute
    // this from, same honesty caveat as UsageStore.litersPerMessage being a rough constant.
    private var estimatedLearningGained: Int {
        max(0, Int((Double(percentChange) * 0.4) + (Double(manualSolvesThisWeek) * 0.5)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("This week")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            statLine(
                prefix: "You used AI",
                highlight: "\(abs(percentChange))%",
                suffix: percentChange >= 0 ? "less than last week" : "more than last week"
            )
            statLine(prefix: "You solved", highlight: "\(manualSolvesThisWeek)", suffix: "problems manually")
            statLine(prefix: "Estimated learning gained:", highlight: "+\(estimatedLearningGained)%", suffix: "")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func statLine(prefix: String, highlight: String, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(prefix)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(highlight)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.accentGreen)
                if !suffix.isEmpty {
                    Text(suffix)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }
}

#Preview {
    WeeklyReportCard(usageStore: UsageStore(), activityStore: ActivityStore())
        .padding()
        .background(AppTheme.background)
}
