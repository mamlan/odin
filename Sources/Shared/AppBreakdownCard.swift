import SwiftUI

// Shared between HomeView (today, via bySiteTotals(forLastDays: 1)) and ProgressStatsView's AI
// Usage section (a selectable window) — same card, different window into UsageStore.bySiteTotals.
struct AppBreakdownCard: View {
    let title: String
    let totals: [String: Int]

    private var sortedEntries: [(site: String, count: Int)] {
        totals.map { ($0.key, $0.value) }.sorted { $0.count > $1.count }
    }

    private var maxCount: Int {
        sortedEntries.first?.count ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.statLabel)
                .foregroundStyle(AppTheme.textSecondary)

            if sortedEntries.isEmpty {
                Text("No messages sent yet.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                VStack(spacing: 14) {
                    ForEach(sortedEntries, id: \.site) { entry in
                        row(site: entry.site, count: entry.count)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func row(site: String, count: Int) -> some View {
        HStack(spacing: 12) {
            AppIconBadge(siteId: site, size: 34)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(AISiteCatalog.displayName(for: site))
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(count)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(AppTheme.surface)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(AISiteCatalog.accentColor(for: site))
                            .frame(width: geometry.size.width * (Double(count) / Double(maxCount)))
                    }
                }
                .frame(height: 5)
            }
        }
    }
}

#Preview {
    AppBreakdownCard(title: "By app today", totals: ["chatgpt": 3, "claude": 1, "gemini": 2])
        .padding()
        .background(AppTheme.background)
}
