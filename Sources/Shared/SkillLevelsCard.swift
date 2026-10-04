import SwiftUI

// Lifetime, not windowed — mastery in a category shouldn't reset just because CategoryHeatmapCard's
// 30-day window rolls past a busy stretch. Built from ActivityStore.allTimeCount(category:), the
// same lifetime counter "Beat ChatGPT" and friends already use.
struct SkillLevelsCard: View {
    let activityStore: ActivityStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Skills")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(spacing: 10) {
                ForEach(ActivityCategory.allCases) { category in
                    row(category)
                }
            }
        }
        .cardStyle()
    }

    private func row(_ category: ActivityCategory) -> some View {
        let count = activityStore.allTimeCount(category: category)
        let level = SkillLevelCatalog.level(for: count)
        let intoLevel = count - SkillLevelCatalog.thresholdCount(for: level)
        let forNextLevel = SkillLevelCatalog.thresholdCount(for: level + 1) - SkillLevelCatalog.thresholdCount(for: level)
        let progress = forNextLevel > 0 ? min(1, Double(intoLevel) / Double(forNextLevel)) : 1

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(category.rawValue)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(SkillLevelCatalog.title(for: level))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.surface)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.accentGreen)
                        .frame(width: geometry.size.width * progress)
                }
            }
            .frame(height: 6)
        }
    }
}

#Preview {
    SkillLevelsCard(activityStore: ActivityStore())
        .padding()
        .background(AppTheme.background)
}
