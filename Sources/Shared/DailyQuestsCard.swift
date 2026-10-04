import SwiftUI

struct DailyQuestsCard: View {
    let quests: [DailyQuestDefinition]
    let isComplete: (DailyQuestDefinition) -> Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's quests")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(spacing: 8) {
                ForEach(quests) { quest in
                    row(quest)
                }
            }
        }
        .cardStyle()
    }

    private func row(_ quest: DailyQuestDefinition) -> some View {
        let done = isComplete(quest)
        return HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 16))
                .foregroundStyle(done ? AppTheme.accentGreen : AppTheme.textTertiary)
            Image(systemName: quest.iconName)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(width: 16)
            Text(quest.title)
                .font(.system(size: 13))
                .foregroundStyle(done ? AppTheme.textSecondary : AppTheme.textPrimary)
                .strikethrough(done)
            Spacer()
            Text("+\(quest.xpReward)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.accentGreen)
        }
    }
}

#Preview {
    DailyQuestsCard(quests: Array(DailyQuestCatalog.all.prefix(3))) { $0.id == "solve-puzzle" }
        .padding()
        .background(AppTheme.background)
}
