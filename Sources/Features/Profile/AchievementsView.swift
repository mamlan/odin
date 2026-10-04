import SwiftUI

// Extracted from ProfileView's old "Record" segment into its own sheet-presentable screen, part
// of turning Profile into a navigable list of rows (Progress / Achievements / Journal / Settings)
// matching the reference mockup's Settings-tab pattern, rather than one screen with an inline
// segmented picker.
struct AchievementsView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let context = BadgeContext(usageStore: usageStore, activityStore: activityStore, focusSessionStore: focusSessionStore)
        ScrollView {
            VStack(spacing: 8) {
                ForEach(BadgeCatalog.all) { badge in
                    BadgeRow(badge: badge, context: context)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Achievements")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

struct BadgeRow: View {
    let badge: BadgeDefinition
    let context: BadgeContext

    private var isUnlocked: Bool { badge.isUnlocked(context) }
    private var progress: Double { badge.progress(context) }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 40, height: 40)
                Image(systemName: badge.iconName)
                    .font(.system(size: 17))
                    .foregroundStyle(AppTheme.accentGreen)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(badge.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)

                if isUnlocked {
                    Text(badge.subtitle)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                } else {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(AppTheme.surface)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(AppTheme.accentGreen)
                                .frame(width: geometry.size.width * progress)
                        }
                    }
                    .frame(height: 5)
                }
            }

            Spacer()

            Text("+\(badge.xpReward) XP")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isUnlocked ? AppTheme.textTertiary : AppTheme.accentGreen)
        }
        .cardStyle(greenTinted: true)
    }
}

#Preview {
    NavigationStack {
        AchievementsView()
            .environmentObject(UsageStore())
            .environmentObject(ActivityStore())
            .environmentObject(FocusSessionStore())
    }
}
