import SwiftUI

// Fixed category order (not sorted by count) so the card reads the same way every time you
// check it — matches how AppBreakdownCard sorts by count instead, which is intentional there
// since "which app is worst" is the point, but here the point is a stable at-a-glance shape.
struct CategoryHeatmapCard: View {
    let totals: [ActivityCategory: Int]

    private var maxCount: Int {
        max(1, totals.values.max() ?? 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Where your effort went")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            if totals.isEmpty {
                Text("Log some manual work or focus sessions to see this fill in.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                VStack(spacing: 10) {
                    ForEach(ActivityCategory.allCases) { category in
                        row(category: category, count: totals[category] ?? 0)
                    }
                }
            }
        }
        .cardStyle()
    }

    private func row(category: ActivityCategory, count: Int) -> some View {
        HStack(spacing: 10) {
            Text(category.rawValue)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(width: 84, alignment: .leading)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.surface)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.accentGreen)
                        .frame(width: max(4, geometry.size.width * (Double(count) / Double(maxCount))))
                }
            }
            .frame(height: 14)

            Text("\(count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(width: 20, alignment: .trailing)
        }
    }
}

#Preview {
    CategoryHeatmapCard(totals: [.programming: 8, .writing: 6, .math: 3, .research: 4, .planning: 7])
        .padding()
        .background(AppTheme.background)
}
