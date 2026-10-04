import SwiftUI

// Matches the reference mockup's Settings tab: a flat list of icon + title + subtitle + chevron
// rows, split into our own feature (Reasoning) and most of the mockup's Settings screen rows, each
// opening its own screen. Journal moved to the Think tab (its entry point is the "Today's Journal"
// card there), Progress is reached from Think's "Your thinking" card, and Focus Schedule moved to
// the Focus tab. Achievements was removed from navigation at the product owner's request.
struct ProfileView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var badgeXPStore: BadgeXPStore
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var router: TabRouter

    @State private var showingReasoning = false
    @State private var showingAIApps = false
    @State private var showingNotifications = false
    @State private var showingThinkingScoreInfo = false
    @State private var showingAccount = false
    @State private var showingHelpSupport = false
    @State private var showingAbout = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    VStack(spacing: 10) {
                        row(icon: "brain.head.profile", title: "Reasoning", subtitle: reasoningSubtitle) {
                            showingReasoning = true
                        }
                    }

                    Text("Settings")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 10) {
                        row(icon: "apps.iphone", title: "AI Apps", subtitle: "Choose which apps to monitor") {
                            showingAIApps = true
                        }
                        row(icon: "bell.fill", title: "Notifications", subtitle: "Reminders and alerts") {
                            showingNotifications = true
                        }
                        row(icon: "gauge.with.dots.needle.67percent", title: "Thinking Score", subtitle: "How it's calculated") {
                            showingThinkingScoreInfo = true
                        }
                        row(icon: "person.crop.circle.fill", title: "Account", subtitle: "Manage your profile") {
                            showingAccount = true
                        }
                        row(icon: "questionmark.circle.fill", title: "Help & Support", subtitle: "FAQs and contact") {
                            showingHelpSupport = true
                        }
                        row(icon: "info.circle.fill", title: "About", subtitle: "Version 1.0.0") {
                            showingAbout = true
                        }
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .navigationDestination(isPresented: $showingReasoning) { ReasoningView() }
            .navigationDestination(isPresented: $showingAIApps) { BlockedAppsView() }
            .navigationDestination(isPresented: $showingNotifications) { NotificationsSettingsView() }
            .navigationDestination(isPresented: $showingThinkingScoreInfo) { ThinkingScoreInfoView() }
            .navigationDestination(isPresented: $showingAccount) { AccountView() }
            .navigationDestination(isPresented: $showingHelpSupport) { HelpSupportView() }
            .navigationDestination(isPresented: $showingAbout) { AboutView() }
            .onAppear {
                let context = BadgeContext(usageStore: usageStore, activityStore: activityStore, focusSessionStore: focusSessionStore)
                badgeXPStore.checkForCompletions(context: context, xpStore: xpStore)
            }
            .onChange(of: router.dismissToken) { _, _ in
                showingReasoning = false
            }
        }
    }

    private var reasoningSubtitle: String {
        guard let latest = assessmentStore.latestResult else { return "Take a snapshot of your abilities" }
        return "Last check: \(latest.date.formatted(date: .abbreviated, time: .omitted))"
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text("Profile")
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            LevelProgressCard(xpStore: xpStore)
        }
    }

    private func row(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(subtitle)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .cardStyle()
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ProfileView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(JournalStore())
        .environmentObject(XPStore())
        .environmentObject(BadgeXPStore())
        .environmentObject(AssessmentStore())
        .environmentObject(TabRouter())
        .environmentObject(UserProfileStore())
        .environmentObject(AppBlockingService())
        .environmentObject(FocusScheduleStore())
}
