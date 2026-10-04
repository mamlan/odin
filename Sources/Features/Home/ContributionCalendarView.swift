import SwiftUI

// GitHub-style grid: columns are weeks, rows are weekdays, most recent week on the right.
// Reads UsageStore.status(forDay:) per cell rather than duplicating classification logic here.
struct ContributionCalendarView: View {
    @EnvironmentObject private var usageStore: UsageStore

    private let weeksShown = 12
    private let cellSize: CGFloat = 12
    private let cellSpacing: CGFloat = 3
    private let calendar = Calendar.current

    private var weeks: [[String?]] {
        let today = Date()
        let todayWeekday = calendar.component(.weekday, from: today) // 1 = Sunday
        guard let mostRecentSunday = calendar.date(byAdding: .day, value: -(todayWeekday - 1), to: today) else {
            return []
        }
        guard let gridStart = calendar.date(byAdding: .day, value: -(weeksShown - 1) * 7, to: mostRecentSunday) else {
            return []
        }

        return (0..<weeksShown).map { weekIndex in
            (0..<7).map { weekdayIndex -> String? in
                guard let day = calendar.date(byAdding: .day, value: weekIndex * 7 + weekdayIndex, to: gridStart) else {
                    return nil
                }
                return day > today ? nil : UsageStore.dayKey(for: day, calendar: calendar)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Last \(weeksShown) weeks")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: cellSpacing) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        VStack(spacing: cellSpacing) {
                            ForEach(Array(week.enumerated()), id: \.offset) { _, dayKey in
                                cell(for: dayKey)
                            }
                        }
                    }
                }
            }

            legend
        }
        .cardStyle()
    }

    private func cell(for dayKey: String?) -> some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(color(for: dayKey))
            .frame(width: cellSize, height: cellSize)
    }

    private func color(for dayKey: String?) -> Color {
        guard let dayKey else { return .clear }
        switch usageStore.status(forDay: dayKey) {
        case .underLimit: return AppTheme.accentGreen
        case .overWithOverride: return AppTheme.accentYellow
        case .overLimit: return AppTheme.accentRed
        case .noData: return AppTheme.surface
        }
    }

    private var legend: some View {
        HStack(spacing: 10) {
            legendItem(color: AppTheme.accentGreen, label: "Under limit")
            legendItem(color: AppTheme.accentYellow, label: "Over, with override")
            legendItem(color: AppTheme.accentRed, label: "Over limit")
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(AppTheme.textTertiary)
        }
    }
}

#Preview {
    ContributionCalendarView()
        .environmentObject(UsageStore())
        .padding()
        .background(AppTheme.background)
}
