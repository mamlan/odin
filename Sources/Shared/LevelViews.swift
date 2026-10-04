import SwiftUI

// Compact pill for headers (Home, Focus) where space is tight.
struct LevelBadge: View {
    let xpStore: XPStore

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "star.fill")
                .font(.system(size: 10))
                .foregroundStyle(AppTheme.accentGreen)
            Text("Lv \(xpStore.level) · \(xpStore.totalXP) XP")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppTheme.surface)
        .clipShape(Capsule())
    }
}

// Full title + progress bar, used in Profile's header where XP is the headline identity element.
struct LevelProgressCard: View {
    let xpStore: XPStore

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(xpStore.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("Level \(xpStore.level)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.accentGreen)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(AppTheme.surface)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(AppTheme.accentGreen)
                        .frame(width: geometry.size.width * xpStore.progressToNextLevel)
                }
            }
            .frame(height: 8)

            Text("\(xpStore.xpIntoCurrentLevel) / \(xpStore.xpForNextLevel) XP to next level")
                .font(.system(size: 10))
                .foregroundStyle(AppTheme.textTertiary)
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        LevelBadge(xpStore: XPStore())
        LevelProgressCard(xpStore: XPStore())
    }
    .padding()
    .background(AppTheme.background)
}
