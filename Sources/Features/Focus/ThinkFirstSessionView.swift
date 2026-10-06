import SwiftUI

// Think First: a short, guided stretch of thinking before reaching for AI. Pick why you want AI and
// how long to think, then work the problem yourself with a few prompts; your AI apps stay blocked
// meanwhile. Finishing the whole time — not stopping early — earns the chance to open them for a
// short window (see SessionCompleteSheet). That's what sets it apart from the Focus Timer, which
// is just uninterrupted time with no AI access to earn.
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
    @State private var selectedMinutes = 5
    @State private var completedSession: FocusSessionRecord?
    @State private var isVisible = false

    private static let lengths = [5, 10, 15]

    private var activeSession: FocusSession? {
        guard let session = focusSessionStore.activeSession, focusSessionStore.isActive, session.kind == .thinkFirst else { return nil }
        return session
    }

    private var aiAppsAreSetUp: Bool { appBlockingService.isAuthorized && appBlockingService.hasSelection }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session = activeSession {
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
        .bottomActionBar {
            if activeSession != nil {
                SecondaryButton(title: "End session", action: endSession)
            } else {
                PrimaryButton(title: "Start thinking", isEnabled: selectedReason != nil, action: start)
            }
        }
        .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onSessionExpiry(of: focusSessionStore, isVisible: isVisible) { finishSession($0) }
    }

    private func start() {
        guard let selectedReason else { return }
        FocusSessionActions.start(
            kind: .thinkFirst, reason: selectedReason, category: selectedCategory, minutes: selectedMinutes,
            focusSessionStore: focusSessionStore, appBlockingService: appBlockingService
        )
        self.selectedReason = nil
        selectedCategory = nil
    }

    private func endSession() {
        guard let finished = FocusSessionActions.end(
            focusSessionStore: focusSessionStore,
            usageStore: usageStore, activityStore: activityStore, challengeStore: challengeStore,
            xpStore: xpStore, appBlockingService: appBlockingService
        ) else { return }
        completedSession = finished
    }

    // The thinking time ran out while this screen was open (or was found expired when it came back).
    private func finishSession(_ finished: FocusSessionRecord) {
        FocusSessionActions.complete(
            finished,
            usageStore: usageStore, activityStore: activityStore, challengeStore: challengeStore,
            xpStore: xpStore, appBlockingService: appBlockingService
        )
        completedSession = finished
    }

    private var startSessionCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 56, height: 56)
                Image(systemName: "brain")
                    .font(.system(size: 22))
                    .foregroundStyle(AppTheme.accentGreen)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 6) {
                Text("Think first.")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(aiAppsAreSetUp
                     ? "Spend a few minutes working the problem yourself. Your AI apps stay blocked while you think \u{2014} finish, and you can open them for about \(AIAccessGate.accessWindowMinutes) minutes."
                     : "Spend a few minutes working the problem yourself before you ask AI.")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("How long do you want to think?")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                HStack(spacing: 8) {
                    ForEach(Self.lengths, id: \.self) { minutes in
                        Button {
                            selectedMinutes = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(.statLabel)
                                .foregroundStyle(selectedMinutes == minutes ? AppTheme.onAccentGreen : AppTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(selectedMinutes == minutes ? AppTheme.accentGreen : AppTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(minutes) minutes")
                        .accessibilityAddTraits(selectedMinutes == minutes ? .isSelected : [])
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
                                    .accessibilityHidden(true)
                            }
                            .padding(12)
                            .background(selectedReason == reason ? AppTheme.accentGreenDim : AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedReason == reason ? .isSelected : [])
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
                            .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardStyle()
    }

    private func activeSessionCard(_ session: FocusSession) -> some View {
        VStack(spacing: 18) {
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                let remaining = max(0, session.endsAt.timeIntervalSince(context.date))
                let total = TimeInterval(session.durationMinutes * 60)
                ProgressRing(progress: total > 0 ? remaining / total : 0, lineWidth: 14)
                    .frame(width: 176, height: 176)
                    .overlay(
                        Text(formattedCountdown(remaining))
                            .font(.heroNumber)
                            .foregroundStyle(AppTheme.textPrimary)
                            .minimumScaleFactor(0.6)
                            .monospacedDigit()
                    )
            }

            VStack(spacing: 2) {
                Text("You got this. Keep thinking.")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Thinking about \u{2014} \(session.reason.rawValue)")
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

            if aiAppsAreSetUp {
                Text("Your AI apps are blocked while you think. Finish to open them for about \(AIAccessGate.accessWindowMinutes) minutes.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle(greenTinted: true)
    }

    private func promptRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\u{2022}")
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
