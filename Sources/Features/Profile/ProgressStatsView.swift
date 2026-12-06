import SwiftUI
import Charts

// Named to avoid colliding with SwiftUI.ProgressView. Rebuilt to match the reference mockup's
// "Progress" tab: a weekly bar strip + 3-stat row, a dynamic insight card, a daily Thinking Score
// bar chart, and an AI Usage sub-view with its own Today/7 Days/30 Days range. Presented as a
// sheet from Profile's root list.
struct ProgressStatsView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @Environment(\.dismiss) private var dismiss

    private enum Section: String, CaseIterable { case overview = "Overview", aiUsage = "AI Usage" }
    @State private var section: Section = .overview

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                sectionPicker

                switch section {
                case .overview: overview
                case .aiUsage: AIUsageSection()
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private var sectionPicker: some View {
        HStack(spacing: 4) {
            ForEach(Section.allCases, id: \.self) { option in
                Button {
                    section = option
                } label: {
                    Text(option.rawValue)
                        .font(.statLabel)
                        .foregroundStyle(section == option ? AppTheme.onAccentGreen : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(section == option ? AppTheme.accentGreen : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Overview

    private var overview: some View {
        VStack(spacing: 12) {
            weeklyThinkingCard
            insightCard
            dailyScoreChart
            WeeklyReportCard(usageStore: usageStore, activityStore: activityStore)

            SkillLevelsCard(activityStore: activityStore)
            CategoryHeatmapCard(totals: activityStore.categoryTotals(forLastDays: 30))

            StatGridCard(title: "Streaks", stats: [
                ("Current streak", "\(usageStore.streak)d"),
                ("Longest streak", "\(usageStore.longestStreak)d"),
                ("Hours w/o AI", "\(usageStore.hoursWithoutAI)"),
            ])
            StatGridCard(title: "Impact", stats: [
                ("Water saved", ImpactFormatter.water(liters: usageStore.totalLitersSaved)),
                ("XP earned (30d)", "\(xpStore.xpEarned(forLastDays: 30))"),
                ("Tasks (all time)", "\(activityStore.allTimeManualWorkCount())"),
            ])
            Text(ImpactFormatter.waterFootnote)
                .scaledFont(size: 11)
                .foregroundStyle(AppTheme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
        }
    }

    private var weeklyThinkingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your thinking this week")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 5) {
                ForEach(Array((0..<7).reversed()), id: \.self) { offset in
                    let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
                    let status = usageStore.status(forDay: UsageStore.dayKey(for: date))
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(color(for: status))
                        .frame(height: 28)
                }
            }

            HStack(spacing: 0) {
                statColumn(value: "\(focusSessionStore.sessionCount(forLastDays: 7))", label: "Independent sessions")
                statColumn(value: "\(activityStore.manualWorkCount(forLastDays: 7))", label: "Manual work logged")
                statColumn(value: "\(Int(focusSessionStore.averageSessionMinutes(forLastDays: 7)))m", label: "Avg focus session")
            }
        }
        .cardStyle()
    }

    private func statColumn(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .scaledFont(size: 18, weight: .bold, design: .rounded)
                .foregroundStyle(AppTheme.textPrimary)
            Text(label)
                .scaledFont(size: 10)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func color(for status: DayStatus) -> Color {
        switch status {
        case .underLimit: return AppTheme.accentGreen
        case .overWithOverride: return AppTheme.accentYellow
        case .overLimit: return AppTheme.accentRed
        case .noData: return AppTheme.surfaceElevated
        }
    }

    // Only shown when there's a real prior week to compare against — no insight is better than a
    // fabricated one.
    private var insightCard: some View {
        let thisWeek = focusSessionStore.totalFocusMinutes(forLastDays: 7)
        let lastWeek = focusSessionStore.totalFocusMinutes(forLastDays: 7, offsetDays: 7)

        return Group {
            if lastWeek > 0 {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: thisWeek >= lastWeek ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(AppTheme.accentGreen)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("This week's insight")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(thisWeek >= lastWeek
                             ? "You're spending more time thinking independently."
                             : "You spent less time in focus sessions this week.")
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textPrimary)
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Last week").scaledFont(size: 10).foregroundStyle(AppTheme.textTertiary)
                                Text("\(lastWeek)m").scaledFont(size: 13, weight: .semibold).foregroundStyle(AppTheme.textSecondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("This week").scaledFont(size: 10).foregroundStyle(AppTheme.textTertiary)
                                Text("\(thisWeek)m").scaledFont(size: 13, weight: .semibold).foregroundStyle(AppTheme.accentGreen)
                            }
                        }
                    }
                }
                .cardStyle(greenTinted: true)
            }
        }
    }

    private var dailyScoreChart: some View {
        let history = ThinkingScoreHistory.current(journalStore: journalStore, usageStore: usageStore, scoreLog: scoreLog)
        let points: [(day: String, score: Int)] = (0..<7).reversed().map { offset in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let score = history.score(daysAgo: offset)
            let formatter = DateFormatter()
            formatter.dateFormat = "E"
            return (formatter.string(from: date), score)
        }

        return VStack(alignment: .leading, spacing: 10) {
            Text("Thinking Score this week")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            Chart(points, id: \.day) { point in
                BarMark(x: .value("Day", point.day), y: .value("Score", point.score))
                    .foregroundStyle(AppTheme.accentGreen)
                    .cornerRadius(4)
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
                AxisMarks(position: .leading, values: [0, 50, 100]) {
                    AxisGridLine().foregroundStyle(AppTheme.border)
                    AxisValueLabel().foregroundStyle(AppTheme.textTertiary)
                }
            }
            .chartXAxis {
                AxisMarks { AxisValueLabel().foregroundStyle(AppTheme.textTertiary) }
            }
            .frame(height: 140)
        }
        .cardStyle()
    }
}

// MARK: AI Usage sub-view

private struct AIUsageSection: View {
    @EnvironmentObject private var usageStore: UsageStore
    @State private var range: Range = .today

    private enum Range: String, CaseIterable {
        case today = "Today", week = "7 Days", month = "30 Days"
        var days: Int {
            switch self {
            case .today: return 1
            case .week: return 7
            case .month: return 30
            }
        }
    }

    private var totalMinutes: Int {
        (0..<range.days).reduce(0) { total, offset in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            return total + usageStore.aiMinutes(forDay: UsageStore.dayKey(for: date))
        }
    }

    private var previousWindowMinutes: Int {
        (range.days..<(range.days * 2)).reduce(0) { total, offset in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            return total + usageStore.aiMinutes(forDay: UsageStore.dayKey(for: date))
        }
    }

    private var deltaPercent: Int? {
        guard previousWindowMinutes > 0 else { return nil }
        return Int((Double(totalMinutes - previousWindowMinutes) / Double(previousWindowMinutes)) * 100)
    }

    var body: some View {
        VStack(spacing: 16) {
            rangePicker

            VStack(alignment: .leading, spacing: 6) {
                Text("Total AI usage")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(formattedMinutes(totalMinutes))
                        .font(.heroNumber)
                        .foregroundStyle(AppTheme.textPrimary)
                    if let deltaPercent, deltaPercent != 0 {
                        HStack(spacing: 3) {
                            Image(systemName: deltaPercent < 0 ? "arrow.down" : "arrow.up")
                                .font(.system(size: 10, weight: .bold))
                            Text("\(abs(deltaPercent))%")
                                .scaledFont(size: 13, weight: .semibold)
                        }
                        .foregroundStyle(deltaPercent < 0 ? AppTheme.accentGreen : AppTheme.accentRed)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            AppBreakdownCard(title: "By app", totals: usageStore.bySiteTotals(forLastDays: range.days))
        }
    }

    private var rangePicker: some View {
        HStack(spacing: 4) {
            ForEach(Range.allCases, id: \.self) { option in
                Button {
                    range = option
                } label: {
                    Text(option.rawValue)
                        .font(.statLabel)
                        .foregroundStyle(range == option ? AppTheme.onAccentGreen : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(range == option ? AppTheme.accentGreen : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func formattedMinutes(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        return hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
    }
}

#Preview {
    NavigationStack {
        ProgressStatsView()
            .environmentObject(UsageStore())
            .environmentObject(ActivityStore())
            .environmentObject(FocusSessionStore())
            .environmentObject(XPStore())
            .environmentObject(JournalStore())
            .environmentObject(ScoreLogStore())
    }
}
