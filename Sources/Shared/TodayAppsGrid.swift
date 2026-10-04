import SwiftUI

// Compact icon-tile version of "which apps today," for Home — distinct from AppBreakdownCard's
// bar-list style, which stays as the detailed view (Profile's 30-day breakdown). Counts messages,
// not time — the app has no per-app time data, only message counts, and this deliberately
// doesn't imply otherwise.
struct TodayAppsGrid: View {
    let totals: [String: Int]

    private var sortedSiteIds: [String] {
        totals.filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
            .map(\.key)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's AI apps")
                .font(.statLabel)
                .foregroundStyle(AppTheme.textSecondary)

            if sortedSiteIds.isEmpty {
                Text("Nothing logged yet today.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(sortedSiteIds, id: \.self) { siteId in
                            tile(for: siteId)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func tile(for siteId: String) -> some View {
        VStack(spacing: 8) {
            AppIconBadge(siteId: siteId, size: 44)
            Text("\(totals[siteId] ?? 0)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
        }
        .frame(width: 68)
        .padding(.vertical, 12)
        .background(AppTheme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

#Preview {
    TodayAppsGrid(totals: ["chatgpt": 3, "claude": 1, "gemini": 2])
        .padding()
        .background(AppTheme.background)
}
