import SwiftUI

// Profile: who you are, your Thinking Score at a glance, then the settings screens grouped by what
// they're for. Journal lives in the Think tab and Focus Schedule in the Focus tab.
struct ProfileView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @EnvironmentObject private var router: TabRouter

    @State private var showingScoreDetails = false
    @State private var showingAssessmentIntro = false
    @State private var showingReasoning = false
    @State private var showingThinkingScoreInfo = false
    @State private var showingAccount = false
    @State private var showingPrivacy = false
    @State private var showingHelpSupport = false
    @State private var showingAbout = false

    var body: some View {
        let metrics = makeMetrics()
        return NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    titleBar
                        // Leaves the artwork behind showing between the title and the name.
                        .padding(.bottom, 135)
                    VStack(spacing: 14) {
                        identityRow
                        ProfileScoreCard(
                            metrics: metrics,
                            assessmentTitle: assessmentButtonTitle,
                            onOpenScore: { showingScoreDetails = true },
                            onAssessment: openAssessment
                        )
                    }

                    SettingsSection(title: "Your thinking", rows: [
                        SettingsRowItem(icon: "brain", title: "Reasoning Assessment", subtitle: "See how your abilities are developing") {
                            showingReasoning = true
                        },
                        SettingsRowItem(icon: "chart.bar", title: "Thinking Score", subtitle: "How it\u{2019}s calculated") {
                            showingThinkingScoreInfo = true
                        },
                    ])

                    SettingsSection(title: "App", rows: [
                        SettingsRowItem(icon: "person", title: "Account", subtitle: "Profile, AI apps and reminders") {
                            showingAccount = true
                        },
                    ])

                    SettingsSection(title: "Privacy", rows: [
                        SettingsRowItem(icon: "checkmark.shield", title: "Privacy", subtitle: "Data, permissions, and sharing") {
                            showingPrivacy = true
                        },
                    ])

                    SettingsSection(title: "Support", rows: [
                        SettingsRowItem(icon: "questionmark.circle", title: "Help & Support", subtitle: "FAQs and contact") {
                            showingHelpSupport = true
                        },
                    ])

                    Button { showingAbout = true } label: {
                        Text("Odin \u{00B7} Version \(AppConfig.versionString)")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .background(alignment: .top) { creationBackdrop }
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showingScoreDetails) { ProgressStatsView() }
            .navigationDestination(isPresented: $showingReasoning) { ReasoningView() }
            .navigationDestination(isPresented: $showingThinkingScoreInfo) { ThinkingScoreInfoView() }
            .navigationDestination(isPresented: $showingAccount) { AccountView() }
            .navigationDestination(isPresented: $showingPrivacy) { PrivacyView() }
            .navigationDestination(isPresented: $showingHelpSupport) { HelpSupportView() }
            .navigationDestination(isPresented: $showingAbout) { AboutView() }
            .sheet(isPresented: $showingAssessmentIntro) { AssessmentIntroView() }
            .onChange(of: router.dismissToken) { _, _ in
                showingReasoning = false
                showingAssessmentIntro = false
            }
            // The weekly reminder lands here and opens the check straight away.
            .onAppear(perform: openPendingAssessment)
            .onChange(of: router.pendingAssessment) { _, _ in openPendingAssessment() }
        }
    }

    // MARK: Header

    // The Creation of Adam behind the top of the screen, reaching up under the status bar. The
    // picture has no sky of its own, so a warm glow behind the hands stands in for it. The whole
    // thing is dimmed so the title and name stay readable, and fades out behind the name.
    private var creationBackdrop: some View {
        // Taller than any iPhone's status bar area, so the glow always reaches the top edge.
        let statusBarReach: CGFloat = 62
        return ZStack(alignment: .top) {
            RadialGradient(
                colors: [Color(red: 0.76, green: 0.65, blue: 0.48), Color(red: 0.16, green: 0.15, blue: 0.12)],
                center: UnitPoint(x: 0.54, y: 0.52),
                startRadius: 10,
                endRadius: 250
            )
            Image("ProfileCreation")
                .resizable()
                .scaledToFit()
                .scaleEffect(1.04, anchor: .topLeading)
                .padding(.top, statusBarReach)
        }
        .frame(height: 380)
        .clipped()
        .opacity(0.54)
        .mask(
            LinearGradient(
                stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom
            )
        )
        .offset(y: -statusBarReach)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var titleBar: some View {
        HStack {
            Text("Profile")
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Button { showingAccount = true } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Account settings")
        }
    }

    private var identityRow: some View {
        Button { showingAccount = true } label: {
            HStack(spacing: 16) {
                avatar
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayName)
                        .scaledFont(size: 21, weight: .semibold)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text("Building better thinking habits.")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your account")
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(AppTheme.surfaceGreenTinted)
            Circle()
                .stroke(AppTheme.borderGreenTinted, lineWidth: 1)
            if initials.isEmpty {
                Image(systemName: "person.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(AppTheme.accentGreen)
            } else {
                Text(initials)
                    .scaledFont(size: 26, weight: .semibold, design: .rounded)
                    .foregroundStyle(AppTheme.accentGreen)
            }
        }
        .frame(width: 68, height: 68)
        .accessibilityHidden(true)
    }

    private var displayName: String {
        let name = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Your profile" : name
    }

    private var initials: String {
        profile.name
            .split(whereSeparator: \.isWhitespace)
            .prefix(2)
            .compactMap { $0.first.map { String($0).uppercased() } }
            .joined()
    }

    // MARK: Assessment button

    private var assessmentButtonTitle: String {
        guard !assessmentStore.isEligibleForRetest else { return "Take Reasoning Assessment" }
        let days = assessmentStore.daysUntilEligible
        return "Next assessment in \(days) day\(days == 1 ? "" : "s")"
    }

    private func openPendingAssessment() {
        guard router.pendingAssessment else { return }
        router.pendingAssessment = false
        openAssessment()
    }

    // Inside the cooldown there's nothing to start, so this opens the results instead.
    private func openAssessment() {
        if assessmentStore.isEligibleForRetest {
            showingAssessmentIntro = true
        } else {
            showingReasoning = true
        }
    }

    // MARK: Score data

    // 60 days: the last 30 for the sub-scores, the 30 before for their comparisons.
    private func makeMetrics() -> ProfileMetrics {
        let calendar = Calendar.current
        let days: [DayActivity] = (0..<(ProfileMetrics.windowDays * 2)).map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let key = UsageStore.dayKey(for: date)
            return DayActivity(
                independentMinutes: focusSessionStore.totalFocusMinutes(forLastDays: 1, offsetDays: offset),
                aiMinutes: usageStore.aiMinutes(forDay: key),
                journaled: journalStore.hasEntry(forDay: key)
            )
        }
        let ranked = assessmentStore.results.sorted { $0.date > $1.date }
        return ProfileMetrics.compute(
            days: days,
            scores: ThinkingScoreHistory.current(journalStore: journalStore, usageStore: usageStore, scoreLog: scoreLog).scores,
            goalMinutes: profile.dailyThinkingGoalMinutes,
            latestAssessment: ranked.first?.composite,
            previousAssessment: ranked.dropFirst().first?.composite
        )
    }
}

#Preview {
    ProfileView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(JournalStore())
        .environmentObject(XPStore())
        .environmentObject(AssessmentStore())
        .environmentObject(ScoreLogStore())
        .environmentObject(TabRouter())
        .environmentObject(UserProfileStore())
        .environmentObject(FocusScheduleStore())
}
