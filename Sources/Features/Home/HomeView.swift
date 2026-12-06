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
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var router: TabRouter
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var followUpStore: FollowUpStore
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @State private var presentedFollowUp: AIFollowUp?
    @State private var showingAssessmentIntro = false
    @State private var presentedReviewItem: ReviewItem?

    private var todaysReviewItem: ReviewItem? {
        reviewStore.nextItem(journalStore: journalStore, activityStore: activityStore)
    }

    private var limitReached: Bool {
        usageStore.remaining <= 0
    }

    private var scoreHistory: ThinkingScoreHistory {
        ThinkingScoreHistory.current(journalStore: journalStore, usageStore: usageStore, scoreLog: scoreLog)
    }

    // Says what today is doing to the score, and what would change that.
    private func scoreSubtitle(_ history: ThinkingScoreHistory) -> String {
        let today = history.today
        if today.isOverLimit {
            return history.wasOverYesterday
                ? "Over your limit of \(today.limit) AI openings two days running, so your score dropped."
                : "Over today\u{2019}s limit of \(today.limit) AI openings. Going over again tomorrow would cost 2 points."
        }
        if !today.blocking {
            return "Turn on AI blocking so today can count. Open Profile, then Account, then AI Apps."
        }
        if !today.journaled {
            return "Journal today and stay within \(today.limit) AI openings to raise your score."
        }
        switch (today.solvedPuzzle, today.readPassage) {
        case (true, true): return "Today counts, with both boosts."
        case (true, false): return "Today counts. A reading passage adds one more boost."
        case (false, true): return "Today counts. A puzzle adds one more boost."
        case (false, false): return "Today counts. A puzzle or a reading passage adds a boost."
        }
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
                // during the baseline week too.
                heroRingSection

                if let session = focusSessionStore.activeSession, focusSessionStore.isActive {
                    focusBanner(session)
                }

                if let followUp = followUpStore.due {
                    followUpCard(followUp)
                }

                DailyQuestsCard(quests: dailyQuestStore.todaysQuests, isComplete: dailyQuestStore.isPaid)

                // Due once a week (see AssessmentSchedule) — until it's taken, it stays here.
                if assessmentStore.isEligibleForRetest {
                    weeklyCheckCard
                }

                if let reviewItem = todaysReviewItem {
                    reviewCard(reviewItem)
                }

                ContributionCalendarView()
            }
            .padding(16)
            .background(alignment: .topLeading) { thinkerBackdrop }
        }
        .screenBackground()
        .sheet(isPresented: $showingAssessmentIntro) { AssessmentIntroView() }
        .sheet(item: $presentedReviewItem) { ReviewSheet(item: $0) }
        .sheet(item: $presentedFollowUp) { FollowUpSheet(followUp: $0) }
        .onChange(of: router.pendingFollowUp) { _, _ in openPendingFollowUp() }
        .onChange(of: router.dismissToken) { _, _ in showingAssessmentIntro = false }
        .onAppear {
            followUpStore.refresh()
            openPendingFollowUp()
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

    // The Thinker behind the greeting and score ring, scrolling with them. Drawn larger than the
    // screen from its top-left corner, so the head sits beside the greeting and the figure fills
    // the area down to the first card, where it fades out. "Lighten" lets the picture's black
    // backdrop disappear into the screen's own colour.
    private var thinkerBackdrop: some View {
        Image("HomeThinker")
            .resizable()
            .scaledToFit()
            .mask(
                LinearGradient(
                    stops: [.init(color: .black, location: 0.65), .init(color: .clear, location: 1)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .scaleEffect(1.42, anchor: .topLeading)
            .offset(y: -4)
            .opacity(0.5)
            .blendMode(.lighten)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // A tapped "How did it go?" notification lands here.
    private func openPendingFollowUp() {
        guard router.pendingFollowUp else { return }
        router.pendingFollowUp = false
        followUpStore.refresh()
        presentedFollowUp = followUpStore.due
    }

    private func followUpCard(_ followUp: AIFollowUp) -> some View {
        Button {
            presentedFollowUp = followUp
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("How did it go?")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("\(followUp.task): was your guess right, and what did you learn?")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(greenTinted: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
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
        let history = scoreHistory
        let thinkingScore = history.current
        return VStack(spacing: 16) {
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

            Text(scoreSubtitle(history))
                .font(.appCaption)
                .foregroundStyle(AppTheme.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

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

    private func focusBanner(_ session: FocusSession) -> some View {
        HStack {
            Image(systemName: "target").foregroundStyle(AppTheme.accentGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus session active")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                TimelineView(.periodic(from: Date(), by: 1)) { context in
                    let remaining = max(0, Int(session.endsAt.timeIntervalSince(context.date)))
                    let blocked = appBlockingService.hasSelection && appBlockingService.isFocusSessionBlocking
                    Text(String(format: "%02d:%02d left", remaining / 60, remaining % 60) + (blocked ? " \u{00B7} AI apps blocked" : ""))
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            Spacer()
        }
        .cardStyle(greenTinted: true)
    }

    private var baselineResultCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your baseline is \(usageStore.justMeasuredBaseline) messages a day")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Your daily limit is now \(usageStore.settings.dailyMessageLimit). Change either on the Focus tab, under AI-Free Periods.")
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

    // A small bird asks the question, so it reads as someone checking in rather than a list row.
    private func reviewCard(_ item: ReviewItem) -> some View {
        Button {
            presentedReviewItem = item
        } label: {
            HStack(alignment: .top, spacing: 14) {
                RecallAvatar(size: 54)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("QUICK RECALL")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(1.3)
                            .foregroundStyle(AppTheme.accentGreen)
                        Spacer()
                        ThinkingDots()
                    }

                    // The speech bubble, with its tail pointing back at the bird.
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                            .fill(AppTheme.surface)
                            .frame(width: 12, height: 12)
                            .rotationEffect(.degrees(45))
                            .offset(x: -5, y: 14)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Remember this?")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(item.prompt)
                                .font(.appBody)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    HStack(spacing: 6) {
                        Text("Try to recall it")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.accentGreen)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(greenTinted: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens a short recall exercise")
    }

    private var weeklyCheckCard: some View {
        Button {
            showingAssessmentIntro = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "brain")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Weekly reasoning check")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(assessmentStore.latestResult == nil
                         ? "Take your first check \u{2014} it only takes a couple of minutes."
                         : "It\u{2019}s been a week. See how your thinking has developed.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(greenTinted: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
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
                Text("You're now a \(title.lowercased()). To see it, open Profile and tap your Thinking Score.")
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
        .environmentObject(AssessmentStore())
        .environmentObject(TabRouter())
        .environmentObject(FollowUpStore())
        .environmentObject(ScoreLogStore())
}
