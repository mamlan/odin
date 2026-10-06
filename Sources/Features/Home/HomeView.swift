import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var puzzleStore: PuzzleStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var dailyQuestStore: DailyQuestStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var reviewStore: ReviewStore
    @EnvironmentObject private var router: TabRouter
    @State private var showingLogSheet = false
    @State private var presentedReviewItem: ReviewItem?

    private var todaysReviewItem: ReviewItem? {
        reviewStore.nextItem(journalStore: journalStore, activityStore: activityStore)
    }

    private var limitReached: Bool {
        usageStore.remaining <= 0
    }

    // AI minutes are UsageStore's existing message-to-minutes estimate; independent minutes are
    // real logged focus-session time — no credit for manual-work *counts* here, since those don't
    // carry a real duration to add in honestly. See ThinkingScore for the smoothed formula.
    private var aiMinutesToday: Int { usageStore.aiMinutesToday }
    private var independentMinutesToday: Int { focusSessionStore.totalFocusMinutes(forLastDays: 1) }

    private var thinkingScore: Int {
        ThinkingScore.calculate(independentMinutes: independentMinutesToday, aiMinutes: aiMinutesToday)
    }

    private var thinkingScoreSubtitle: String {
        if aiMinutesToday == 0 {
            return independentMinutesToday > 0
                ? "You haven't reached for AI yet today."
                : "Nothing logged yet today."
        }
        return thinkingScore >= 50
            ? "You're giving yourself more time to think before reaching for AI."
            : "AI did more of today's thinking than you did — a focus session can shift that."
    }

    private var yesterdayKey: String {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        return UsageStore.dayKey(for: yesterday)
    }

    // nil (no arrow shown) when yesterday had nothing to compare against, rather than a
    // meaningless divide-by-zero percentage.
    private var aiUsageDeltaPercent: Int? {
        let yesterday = usageStore.aiMinutes(forDay: yesterdayKey)
        guard yesterday > 0 else { return nil }
        return Int((Double(aiMinutesToday - yesterday) / Double(yesterday)) * 100)
    }

    private var independentDeltaPercent: Int? {
        let yesterday = focusSessionStore.totalFocusMinutes(forLastDays: 1, offsetDays: 1)
        guard yesterday > 0 else { return nil }
        return Int((Double(independentMinutesToday - yesterday) / Double(yesterday)) * 100)
    }

    private func formattedMinutes(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        return hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header

                if usageStore.justMeasuredBaseline > 0 {
                    baselineResultCard
                }

                if usageStore.justUsedFreeze {
                    freezeUsedBanner
                }

                if let category = activityStore.justLeveledUpCategory {
                    skillLevelUpBanner(category)
                }

                // The score always shows — it doesn't depend on a message limit, so it's valid
                // during the baseline week too. The baseline card sits under it rather than
                // replacing it.
                heroRingSection

                if usageStore.isMeasuring {
                    measuringCard
                }

                if let session = focusSessionStore.activeSession, focusSessionStore.isActive {
                    focusBanner(session)
                }

                PrimaryButton(title: "Start Thinking Session", icon: "brain.head.profile") {
                    showingLogSheet = true
                }

                DailyQuestsCard(quests: dailyQuestStore.todaysQuests, isComplete: dailyQuestStore.isPaid)

                if let reviewItem = todaysReviewItem {
                    reviewCard(reviewItem)
                }

                TodayAppsGrid(totals: usageStore.bySiteTotals(forLastDays: 1))

                ActivityTimelineCard(events: activityStore.events(forDay: UsageStore.dayKey(for: Date())))

                ContributionCalendarView()
            }
            .padding(16)
        }
        .screenBackground()
        .sheet(isPresented: $showingLogSheet) { LogAIUseSheet() }
        .sheet(item: $presentedReviewItem) { ReviewSheet(item: $0) }
        .onAppear {
            usageStore.refreshForNewDayIfNeeded()
            dailyQuestStore.checkForCompletions(
                usageStore: usageStore,
                puzzleStore: puzzleStore,
                journalStore: journalStore,
                activityStore: activityStore,
                focusSessionStore: focusSessionStore,
                xpStore: xpStore
            )
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            Text(greeting)
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Button {
                router.selectedTab = .profile
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile and settings")
        }
    }

    private var greeting: String {
        let base: String
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: base = "Good morning"
        case 12..<17: base = "Good afternoon"
        default: base = "Good evening"
        }
        let name = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? base : "\(base), \(name)"
    }

    private var heroRingSection: some View {
        VStack(spacing: 16) {
            ZStack {
                ProgressRing(progress: Double(thinkingScore) / 100, lineWidth: 16)
                    .frame(width: 196, height: 196)

                VStack(spacing: 2) {
                    Text("\(thinkingScore)")
                        .font(.heroNumber)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Thinking Score")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Text(thinkingScoreSubtitle)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            HStack(spacing: 12) {
                deltaStatCard(
                    label: "AI usage",
                    value: formattedMinutes(aiMinutesToday),
                    deltaPercent: aiUsageDeltaPercent,
                    goodWhenNegative: true
                )
                deltaStatCard(
                    label: "Independent thinking",
                    value: formattedMinutes(independentMinutesToday),
                    deltaPercent: independentDeltaPercent,
                    goodWhenNegative: false
                )
            }

            thinkingGoalCard

            // effectiveLimit is a 999 sentinel while measuring (limits are off), so "N of 999"
            // would be nonsense — the baseline card below explains that week instead.
            if !usageStore.isMeasuring {
                Text(limitReached
                     ? "Limit reached. Resets at midnight."
                     : "\(usageStore.usage.count) of \(usageStore.effectiveLimit) messages used today")
                    .scaledFont(size: 10)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // The goal picked in onboarding (editable in Profile -> Account), measured against the same
    // "independent thinking" minutes shown above: completed focus-session time today.
    private var thinkingGoalCard: some View {
        let goal = max(1, profile.dailyThinkingGoalMinutes)
        let done = independentMinutesToday
        let reached = done >= goal
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Daily thinking goal")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                if reached {
                    Label("Reached", systemImage: "checkmark.circle.fill")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)
                } else {
                    Text("\(done) of \(goal) min")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(AppTheme.accentGreen)
                        .frame(width: geometry.size.width * min(1, Double(done) / Double(goal)))
                }
            }
            .frame(height: 6)
            .animation(.easeOut(duration: 0.4), value: done)
            Text(reached
                 ? "You\u{2019}ve hit today\u{2019}s goal. Anything more is a bonus."
                 : done == 0
                    ? "A focus session in the Focus tab counts toward it."
                    : "\(goal - done) more min to reach today\u{2019}s goal.")
                .scaledFont(size: 11)
                .foregroundStyle(AppTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily thinking goal")
        .accessibilityValue(reached ? "Reached. \(done) of \(goal) minutes" : "\(done) of \(goal) minutes")
    }

    private func deltaStatCard(label: String, value: String, deltaPercent: Int?, goodWhenNegative: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.statLabel)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .scaledFont(size: 20, weight: .bold, design: .rounded)
                .foregroundStyle(AppTheme.textPrimary)
            if let deltaPercent, deltaPercent != 0 {
                let isGood = goodWhenNegative ? deltaPercent < 0 : deltaPercent > 0
                HStack(spacing: 3) {
                    Image(systemName: deltaPercent < 0 ? "arrow.down" : "arrow.up")
                        .font(.system(size: 9, weight: .bold))
                    Text("\(abs(deltaPercent))%")
                        .scaledFont(size: 11, weight: .semibold)
                }
                .foregroundStyle(isGood ? AppTheme.accentGreen : AppTheme.accentRed)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func focusBanner(_ session: FocusSession) -> some View {
        HStack {
            Image(systemName: "target").foregroundStyle(AppTheme.accentGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus session active — AI unlocked")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                TimelineView(.periodic(from: Date(), by: 1)) { context in
                    let remaining = max(0, Int(session.endsAt.timeIntervalSince(context.date)))
                    Text(String(format: "%02d:%02d left · %@", remaining / 60, remaining % 60, session.reason.rawValue))
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            Spacer()
        }
        .cardStyle(greenTinted: true)
    }

    private var measuringCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Measuring your baseline")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("Day \(usageStore.measurementDayNumber) of 7")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Text("Use AI as you normally would — limits are off this week. Messages so far today: \(usageStore.usage.count).")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textTertiary)
        }
        .cardStyle(greenTinted: true)
    }

    private var baselineResultCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your baseline is \(usageStore.justMeasuredBaseline) messages a day")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Your daily limit is now \(usageStore.settings.dailyMessageLimit). Change either in Profile → Settings.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            Button("Got it") { usageStore.dismissMeasurementResult() }
                .font(.statLabel)
                .foregroundStyle(AppTheme.accentGreen)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(greenTinted: true)
    }

    private var freezeUsedBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "snowflake")
                .font(.system(size: 18))
                .foregroundStyle(AppTheme.accentGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text("A streak freeze protected you")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Your streak stayed alive despite a missed or over-limit day.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Button {
                usageStore.dismissFreezeUsedNotice()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    // Grow the tap area to Apple's 44 pt minimum without growing the banner.
                    .padding(17)
                    .contentShape(Rectangle())
                    .padding(-17)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .cardStyle(greenTinted: true)
    }

    private func reviewCard(_ item: ReviewItem) -> some View {
        Button {
            presentedReviewItem = item
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.counterclockwise.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(AppTheme.accentGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remember this?")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(item.prompt)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .cardStyle(greenTinted: true)
        }
        .buttonStyle(.plain)
    }

    private func skillLevelUpBanner(_ category: ActivityCategory) -> some View {
        let count = activityStore.allTimeCount(category: category)
        let title = SkillLevelCatalog.title(for: SkillLevelCatalog.level(for: count))
        return HStack(spacing: 10) {
            Image(systemName: "arrow.up.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(AppTheme.accentGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(category.rawValue) leveled up")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("You're now a \(title.lowercased()). See it in Profile → Progress.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Button {
                activityStore.dismissSkillLevelUpNotice()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    // Grow the tap area to Apple's 44 pt minimum without growing the banner.
                    .padding(17)
                    .contentShape(Rectangle())
                    .padding(-17)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .cardStyle(greenTinted: true)
    }

}

#Preview {
    HomeView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(UserProfileStore())
        .environmentObject(PuzzleStore())
        .environmentObject(JournalStore())
        .environmentObject(DailyQuestStore())
        .environmentObject(XPStore())
        .environmentObject(ReviewStore())
        .environmentObject(AppBlockingService())
        .environmentObject(TabRouter())
}
