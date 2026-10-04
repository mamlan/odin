import SwiftUI

// Extracted from the old single-screen FocusView — the reason-gated 60-minute session, now
// reached via the Focus hub's "Think First" card instead of being the whole tab. Logic (start,
// countdown, end, XP/activity logging) is unchanged.
struct ThinkFirstSessionView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var challengeStore: ChallengeStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedReason: FocusReason?
    @State private var selectedCategory: ActivityCategory?
    @State private var completedSession: FocusSessionRecord?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session = focusSessionStore.activeSession, focusSessionStore.isActive, session.kind == .thinkFirst {
                    activeSessionCard(session)
                } else {
                    startSessionCard
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Think First")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
    }

    private func finishSession(_ finished: FocusSessionRecord) {
        activityStore.logFocusSessionCompleted(reason: finished.reason, minutes: finished.actualMinutes, category: finished.category)
        xpStore.award(max(5, finished.actualMinutes / 2), reason: "Focus session")
        appBlockingService.restoreAfterFocusSession()
        challengeStore.checkForCompletions(usageStore: usageStore, activityStore: activityStore, xpStore: xpStore)
        completedSession = finished
    }

    private var startSessionCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 56, height: 56)
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 22))
                    .foregroundStyle(AppTheme.accentGreen)
            }

            VStack(spacing: 6) {
                Text("Think first.")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Before you open an AI app, give yourself 60 minutes to work the problem alone.")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Why do you need AI?")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                VStack(spacing: 6) {
                    ForEach(FocusReason.allCases) { reason in
                        Button {
                            selectedReason = reason
                        } label: {
                            HStack {
                                Text(reason.rawValue)
                                    .font(.appBody)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Image(systemName: selectedReason == reason ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(selectedReason == reason ? AppTheme.accentGreen : AppTheme.textTertiary)
                            }
                            .padding(12)
                            .background(selectedReason == reason ? AppTheme.accentGreenDim : AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                Text("What kind of work? (optional)")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ActivityCategory.allCases) { category in
                            Button {
                                selectedCategory = selectedCategory == category ? nil : category
                            } label: {
                                Text(category.rawValue)
                                    .font(.statLabel)
                                    .foregroundStyle(selectedCategory == category ? AppTheme.onAccentGreen : AppTheme.textPrimary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(selectedCategory == category ? AppTheme.accentGreen : AppTheme.surface)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            PrimaryButton(title: "Start 60-minute session", isEnabled: selectedReason != nil) {
                guard let selectedReason else { return }
                focusSessionStore.start(reason: selectedReason, category: selectedCategory, kind: .thinkFirst)
                appBlockingService.liftForFocusSession()
                if let session = focusSessionStore.activeSession {
                    Task { await FocusNotificationService.scheduleEnd(at: session.endsAt, minutes: session.durationMinutes) }
                }
                self.selectedReason = nil
                self.selectedCategory = nil
            }
        }
        .cardStyle()
    }

    private func activeSessionCard(_ session: FocusSession) -> some View {
        VStack(spacing: 18) {
            ZStack {
                TimelineView(.periodic(from: Date(), by: 1)) { context in
                    let remaining = max(0, session.endsAt.timeIntervalSince(context.date))
                    let total = TimeInterval(session.durationMinutes * 60)
                    ProgressRing(progress: total > 0 ? remaining / total : 0, lineWidth: 14)
                        .frame(width: 176, height: 176)
                        .overlay(
                            Text(formattedCountdown(remaining))
                                .font(.heroNumber)
                                .foregroundStyle(AppTheme.textPrimary)
                        )
                }
            }

            VStack(spacing: 2) {
                Text("You got this. Keep thinking.")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Focusing — \(session.reason.rawValue)")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Try asking yourself:")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textPrimary)
                promptRow("What do I already know?")
                promptRow("What do I need to find out?")
                promptRow("What's the next step?")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()

            if appBlockingService.isAuthorized && appBlockingService.hasSelection {
                Text("Selected AI apps are unshielded for this session.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            SecondaryButton(title: "End session") {
                FocusNotificationService.cancel()
                if let finished = focusSessionStore.end() {
                    finishSession(finished)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle(greenTinted: true)
    }

    private func promptRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundStyle(AppTheme.accentGreen)
            Text(text)
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func formattedCountdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

#Preview {
    NavigationStack {
        ThinkFirstSessionView()
            .environmentObject(UsageStore())
            .environmentObject(ActivityStore())
            .environmentObject(FocusSessionStore())
            .environmentObject(ChallengeStore())
            .environmentObject(XPStore())
            .environmentObject(AppBlockingService())
    }
}
