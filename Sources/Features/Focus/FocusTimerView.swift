import SwiftUI

// Deep Work, with the length and kind of work chosen up front — a plain duration timer, no
// reason-for-AI gate (unlike Think First, this isn't about getting AI access, just uninterrupted
// work time). The AI apps stay blocked until it ends. Runs through the same
// FocusSessionStore/FocusSession machinery with kind: .timer and a fixed neutral FocusReason,
// since the model always carries one but this flow has no real use for it.
struct FocusTimerView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var challengeStore: ChallengeStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss

    // Shared with the Focus tab's big card, so both show the same length.
    @AppStorage("odin.deepWorkMinutes") private var selectedDuration = 25
    @State private var selectedCategory: ActivityCategory?
    @State private var completedSession: FocusSessionRecord?
    @State private var isVisible = false

    private static let presets = [15, 25, 45, 60]

    private var activeSession: FocusSession? {
        guard let session = focusSessionStore.activeSession, focusSessionStore.isActive, session.kind == .timer else { return nil }
        return session
    }

    private var aiAppsAreSetUp: Bool { appBlockingService.isAuthorized && appBlockingService.hasSelection }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session = activeSession {
                    activeSessionCard(session)
                } else {
                    startCard
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Focus Timer")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .bottomActionBar {
            if activeSession != nil {
                SecondaryButton(title: "End session", action: endSession)
            } else {
                PrimaryButton(title: "Start timer", action: start)
            }
        }
        .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onSessionExpiry(of: focusSessionStore, isVisible: isVisible) { finishSession($0) }
    }

    private func start() {
        FocusSessionActions.start(
            kind: .timer, reason: .other, category: selectedCategory, minutes: selectedDuration,
            focusSessionStore: focusSessionStore, appBlockingService: appBlockingService
        )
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

    // A session that ran out while this screen was open (or was found expired when it came back).
    private func finishSession(_ finished: FocusSessionRecord) {
        FocusSessionActions.complete(
            finished,
            usageStore: usageStore, activityStore: activityStore, challengeStore: challengeStore,
            xpStore: xpStore, appBlockingService: appBlockingService
        )
        completedSession = finished
    }

    private var startCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 56, height: 56)
                Image(systemName: "scope")
                    .font(.system(size: 22))
                    .foregroundStyle(AppTheme.accentGreen)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 6) {
                Text("Build deep focus.")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(aiAppsAreSetUp
                     ? "Pick a length and work without distractions. Your AI apps stay blocked until the timer ends."
                     : "Pick a length and work without distractions \u{2014} no reason needed, just time.")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Duration")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                HStack(spacing: 8) {
                    ForEach(Self.presets, id: \.self) { minutes in
                        Button {
                            selectedDuration = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(.statLabel)
                                .foregroundStyle(selectedDuration == minutes ? AppTheme.onAccentGreen : AppTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(selectedDuration == minutes ? AppTheme.accentGreen : AppTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(minutes) minutes")
                        .accessibilityAddTraits(selectedDuration == minutes ? .isSelected : [])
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

            Text("Stay with it.")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            if aiAppsAreSetUp {
                Text("Your AI apps are blocked until the timer ends.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle(greenTinted: true)
    }

    private func formattedCountdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

#Preview {
    NavigationStack {
        FocusTimerView()
            .environmentObject(UsageStore())
            .environmentObject(ActivityStore())
            .environmentObject(FocusSessionStore())
            .environmentObject(ChallengeStore())
            .environmentObject(XPStore())
            .environmentObject(AppBlockingService())
    }
}
