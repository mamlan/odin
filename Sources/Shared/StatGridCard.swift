import SwiftUI

// Replaces Profile's old pattern of one full-width bordered card per stat (17 of them, stacked)
// with the reference mockup's compact multi-column grouping — a handful of cards, a few related
// numbers each, instead of a wall of identical boxes.
struct StatGridCard: View {
    let title: String
    let stats: [(label: String, value: String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.statLabel)
                .foregroundStyle(AppTheme.textSecondary)

            HStack(alignment: .top, spacing: 12) {
                ForEach(stats.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(stats[index].value)
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(stats[index].label)
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .cardStyle()
    }
}

#Preview {
    StatGridCard(title: "This week", stats: [
        ("Current streak", "4 days"),
        ("Longest streak", "9 days"),
        ("Hours without AI", "12"),
    ])
    .padding()
    .background(AppTheme.background)
}
