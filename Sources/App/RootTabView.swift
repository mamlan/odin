import SwiftUI

// 4-tab IA: Home (Thinking Score hero, activity timeline, contribution calendar), Focus
// (start-a-session flow + focus schedule access), Think (journal, daily challenge, reading/logic/
// thought-experiment practice — formerly the single-purpose Puzzle tab), Profile — a flat
// navigable list, not a segmented single screen, matching the reference mockup's Settings-tab
// pattern. Leaderboard existed here briefly (a promoted-out version of ProfileView's old Friends
// sub-tab, MockLeaderboardService-backed) and was removed outright at the product owner's request
// rather than just hidden.
//
// Also owns presenting ThinkFirstReflectionView — opening Odin after tapping "Think it through"
// on the shield can land on any tab, so that check lives here rather than on any one tab's view.
struct RootTabView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var router: TabRouter
    @EnvironmentObject private var contentService: ContentService
    @EnvironmentObject private var followUpStore: FollowUpStore
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var reflectionSession: PendingReflectionSession?
    @State private var accessFailed = false

    var body: some View {
        TabView(selection: $router.selectedTab) {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(RootTab.home)

            FocusView()
                .tabItem {
                    Label("Focus", systemImage: "target")
                }
                .tag(RootTab.focus)

            ThinkView()
                .tabItem {
                    Label("Think", systemImage: "lightbulb.fill")
                }
                .tag(RootTab.think)

            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person.crop.circle.fill")
                }
                .tag(RootTab.profile)
        }
        .tint(AppTheme.accentGreen)
        .fullScreenCover(isPresented: .constant(!usageStore.hasCompletedOnboarding)) {
            OnboardingView()
        }
        .fullScreenCover(item: $reflectionSession) { session in
            ThinkFirstReflectionView(target: session.target, access: session.access) { outcome in
                handle(outcome)
                reflectionSession = nil
            }
        }
        .alert("Couldn\u{2019}t open your AI apps", isPresented: $accessFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Odin couldn\u{2019}t set up the timer that closes them again, so they stay blocked. Check that Screen Time access is on, then try again.")
        }
        .onAppear {
            checkForPendingReflection()
            scoreLog.recordBlocking(appBlockingService.isGuarding)
        }
        // The Thinking Score only counts days with blocking on, so note it whenever it changes.
        .onChange(of: appBlockingService.isGuarding) { _, isGuarding in
            scoreLog.recordBlocking(isGuarding)
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            // Puts the shield back if an access window or focus session ended while Odin was closed.
            appBlockingService.refreshShield()
            scoreLog.recordBlocking(appBlockingService.isGuarding)
            followUpStore.refresh()
            checkForPendingReflection()
            Task { await contentService.refreshIfNeeded() }
        }
    }

    // The shield flags a pending reflection (see ShieldActionExtension) when "Think it through" is
    // tapped, and the person then opens Odin — from the notification it sends, or on their own.
    // Checked on both cold launch (onAppear) and every return-to-foreground (scenePhase), not just
    // Home's onAppear, since that only fires when Home itself is the visible tab.
    private func checkForPendingReflection() {
        guard reflectionSession == nil, let pending = appBlockingService.consumePendingReflection() else { return }
        reflectionSession = PendingReflectionSession(
            target: pending.target,
            access: FocusSessionActions.accessDecision(usageStore: usageStore, appBlockingService: appBlockingService)
        )
    }

    private func handle(_ outcome: ThinkFirstReflectionView.Outcome?) {
        switch outcome {
        case .continuedToApp(let draft):
            guard FocusSessionActions.openAIAccess(usageStore: usageStore, appBlockingService: appBlockingService) else {
                accessFailed = true
                return
            }
            Analytics.track(.thinkFirstOutcome, ["outcome": "continued_to_app"])
            activityStore.logThinkFirstCompleted(bestGuess: draft.guess)
            xpStore.award(5, reason: "Explained your thinking before asking AI")
            scheduleFollowUp(draft)
        case .resolvedWithoutAI(let bestGuess, let skill):
            Analytics.track(.thinkFirstOutcome, ["outcome": "resolved_without_ai"])
            activityStore.logThinkFirstResolvedWithoutAI(bestGuess: bestGuess, category: skill)
            xpStore.award(15, reason: "Solved it without AI")
        case nil:
            break
        }
    }
}

extension RootTabView {
    // Asked as the AI apps close again, to close the loop on what they guessed.
    private func scheduleFollowUp(_ draft: AIFollowUp.Draft) {
        let closes = appBlockingService.accessWindowEnd
            ?? Date().addingTimeInterval(TimeInterval(AIAccessGate.accessWindowMinutes * 60))
        let followUp = AIFollowUp(dueAt: closes, draft: draft)
        followUpStore.add(followUp)
        Task { await FollowUpNotificationService.schedule(followUp) }
    }
}

struct PendingReflectionSession: Identifiable {
    let id = UUID()
    let target: PendingReflectionTarget?
    let access: AIAccessGate.Decision
}

#Preview {
    RootTabView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(ChallengeStore())
        .environmentObject(JournalStore())
        .environmentObject(UserProfileStore())
        .environmentObject(PuzzleStore())
        .environmentObject(XPStore())
        .environmentObject(DailyQuestStore())
        .environmentObject(ReviewStore())
        .environmentObject(AppBlockingService())
        .environmentObject(AssessmentStore())
        .environmentObject(TabRouter())
        .environmentObject(FocusScheduleStore())
        .environmentObject(ContentService())
        .environmentObject(FollowUpStore())
        .environmentObject(ScoreLogStore())
}
