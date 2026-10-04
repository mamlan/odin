import SwiftUI

// 4-tab IA: Home (Thinking Score hero, activity timeline, contribution calendar), Focus
// (start-a-session flow + focus schedule access), Think (journal, daily challenge, reading/logic/
// thought-experiment practice — formerly the single-purpose Puzzle tab), Profile — a flat
// navigable list, not a segmented single screen, matching the reference mockup's Settings-tab
// pattern. Leaderboard existed here briefly (a promoted-out version of ProfileView's old Friends
// sub-tab, MockLeaderboardService-backed) and was removed outright at the product owner's request
// rather than just hidden.
//
// Also owns presenting ThinkFirstReflectionView — the real iOS block screen can foreground this
// app from any tab (ShieldActionExtension responds `.defer`), so that check lives here rather
// than on any one tab's view.
struct RootTabView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var router: TabRouter
    @Environment(\.scenePhase) private var scenePhase

    @State private var reflectionSession: PendingReflectionSession?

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
            ThinkFirstReflectionView(target: session.target) { outcome in
                handle(outcome)
                reflectionSession = nil
            }
        }
        .onAppear { checkForPendingReflection() }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            checkForPendingReflection()
        }
    }

    // The shield defers here (see ShieldActionExtension) whenever "I need this" is tapped on the
    // real iOS block screen, which can foreground the app from any tab — checked on both cold
    // launch (onAppear) and every return-to-foreground (scenePhase), not just Home's onAppear,
    // since that only fires when Home itself is the visible tab.
    private func checkForPendingReflection() {
        guard reflectionSession == nil, let pending = appBlockingService.consumePendingReflection() else { return }
        reflectionSession = PendingReflectionSession(target: pending.target)
    }

    private func handle(_ outcome: ThinkFirstReflectionView.Outcome?) {
        switch outcome {
        case .continuedToApp(let bestGuess):
            Analytics.track(.thinkFirstOutcome, ["outcome": "continued_to_app"])
            appBlockingService.grantAccessAfterReflection()
            usageStore.recordMessage(siteId: "other")
            activityStore.logThinkFirstCompleted(bestGuess: bestGuess)
            xpStore.award(5, reason: "Explained your thinking before asking AI")
        case .resolvedWithoutAI(let bestGuess):
            Analytics.track(.thinkFirstOutcome, ["outcome": "resolved_without_ai"])
            activityStore.logThinkFirstResolvedWithoutAI(bestGuess: bestGuess, category: nil)
            xpStore.award(15, reason: "Solved it without AI")
        case nil:
            break
        }
    }
}

struct PendingReflectionSession: Identifiable {
    let id = UUID()
    let target: PendingReflectionTarget?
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
}
