import SwiftUI

// Profile: who you are, your Thinking Score at a glance, then the settings screens grouped by what
// they're for. Journal lives in the Think tab and Focus Schedule in the Focus tab.
struct ProfileView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var router: TabRouter
    @EnvironmentObject private var sync: CloudSyncService

    @State private var showingScoreDetails = false
    @State private var showingAssessmentIntro = false
    @State private var showingReasoning = false
    @State private var showingAIApps = false
    @State private var showingNotifications = false
    @State private var showingThinkingScoreInfo = false
    @State private var showingAccount = false
    @State private var showingPrivacy = false
    @State private var showingSync = false
    @State private var showingHelpSupport = false
    @State private var showingAbout = false

    private struct Row: Identifiable {
        let id: String
        let icon: String
        let title: String
        let subtitle: String
        var subtitleColor: Color?
        let action: () -> Void

        init(icon: String, title: String, subtitle: String, subtitleColor: Color? = nil, action: @escaping () -> Void) {
            id = title
            self.icon = icon
            self.title = title
            self.subtitle = subtitle
            self.subtitleColor = subtitleColor
            self.action = action
        }
    }

    var body: some View {
        let metrics = makeMetrics()
        return NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    titleBar
                    VStack(spacing: 14) {
                        identityRow
                        ProfileScoreCard(
                            metrics: metrics,
                            assessmentTitle: assessmentButtonTitle,
                            onOpenScore: { showingScoreDetails = true },
                            onAssessment: openAssessment
                        )
                    }

                    section("Your thinking", rows: [
                        Row(icon: "brain", title: "Reasoning Assessment", subtitle: "See how your abilities are developing") {
                            showingReasoning = true
                        },
                        Row(icon: "chart.bar", title: "Thinking Score", subtitle: "How it\u{2019}s calculated") {
                            showingThinkingScoreInfo = true
                        },
                    ])

                    section("AI & Focus", rows: [
                        Row(icon: "square.grid.2x2", title: "AI Apps", subtitle: aiAppsSubtitle) {
                            showingAIApps = true
                        },
                        Row(icon: "bell", title: "Notifications", subtitle: "Reminders and alerts") {
                            showingNotifications = true
                        },
                    ])

                    section("App", rows: [
                        Row(icon: "person", title: "Account", subtitle: "Manage your profile") {
                            showingAccount = true
                        },
                        Row(
                            icon: sync.status.iconName,
                            title: "Sync & Backup",
                            subtitle: sync.status.needsAttention ? sync.status.summary : "iCloud synchronization",
                            subtitleColor: sync.status.needsAttention ? AppTheme.accentYellow : nil
                        ) {
                            showingSync = true
                        },
                    ])

                    section("Privacy", rows: [
                        Row(icon: "checkmark.shield", title: "Privacy", subtitle: "Data, permissions, and sharing") {
                            showingPrivacy = true
                        },
                    ])

                    section("Support", rows: [
                        Row(icon: "questionmark.circle", title: "Help & Support", subtitle: "FAQs and contact") {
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
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showingScoreDetails) { ProgressStatsView() }
            .navigationDestination(isPresented: $showingReasoning) { ReasoningView() }
            .navigationDestination(isPresented: $showingAIApps) { BlockedAppsView() }
            .navigationDestination(isPresented: $showingNotifications) { NotificationsSettingsView() }
            .navigationDestination(isPresented: $showingThinkingScoreInfo) { ThinkingScoreInfoView() }
            .navigationDestination(isPresented: $showingAccount) { AccountView() }
            .navigationDestination(isPresented: $showingPrivacy) { PrivacyView() }
            .navigationDestination(isPresented: $showingSync) { SyncStatusView() }
            .navigationDestination(isPresented: $showingHelpSupport) { HelpSupportView() }
            .navigationDestination(isPresented: $showingAbout) { AboutView() }
            .sheet(isPresented: $showingAssessmentIntro) { AssessmentIntroView() }
            .onChange(of: router.dismissToken) { _, _ in
                showingReasoning = false
                showingAssessmentIntro = false
            }
        }
    }

    // MARK: Header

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

    // Inside the cooldown there's nothing to start, so this opens the results instead.
    private func openAssessment() {
        if assessmentStore.isEligibleForRetest {
            showingAssessmentIntro = true
        } else {
            showingReasoning = true
        }
    }

    private var aiAppsSubtitle: String {
        switch appBlockingService.selection.applicationTokens.count {
        case 0: return "Choose which apps to monitor"
        case 1: return "1 app being monitored"
        case let count: return "\(count) apps being monitored"
        }
    }

    // MARK: Score data

    // 60 days: the last 30 for the score, the 30 before for the "this month" comparisons.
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
            goalMinutes: profile.dailyThinkingGoalMinutes,
            latestAssessment: ranked.first?.composite,
            previousAssessment: ranked.dropFirst().first?.composite
        )
    }

    // MARK: Building blocks

    private func section(_ title: String, rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .scaledFont(size: 12, weight: .medium)
                .tracking(1.2)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(rows) { item in
                    rowView(item)
                    if item.id != rows.last?.id {
                        Divider()
                            .overlay(Color.white.opacity(0.07))
                            .padding(.leading, 60)
                    }
                }
            }
            .background(AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func rowView(_ item: Row) -> some View {
        Button(action: item.action) {
            HStack(spacing: 14) {
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .scaledFont(size: 16, weight: .medium)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(item.subtitle)
                        .font(.appCaption)
                        .foregroundStyle(item.subtitleColor ?? AppTheme.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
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
        .environmentObject(AssessmentStore())
        .environmentObject(TabRouter())
        .environmentObject(UserProfileStore())
        .environmentObject(AppBlockingService())
        .environmentObject(FocusScheduleStore())
        .environmentObject(CloudSyncService())
}
