import SwiftUI

// "Build deep focus without distractions" — a plain duration timer, no reason-for-AI gate
// (unlike Think First, this isn't about justifying AI access, just uninterrupted work time).
// Runs through the same FocusSessionStore/FocusSession machinery with kind: .timer and a fixed
// neutral FocusReason, since the model always carries one but this flow has no real use for it.
struct FocusTimerView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var challengeStore: ChallengeStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDuration = 25
    @State private var selectedCategory: ActivityCategory?
    @State private var completedSession: FocusSessionRecord?

    private static let presets = [15, 25, 45, 60]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session = focusSessionStore.activeSession, focusSessionStore.isActive, session.kind == .timer {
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
        .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
    }

    private func finishSession(_ finished: FocusSessionRecord) {
        activityStore.logDeepWorkCompleted(minutes: finished.actualMinutes, category: finished.category)
        xpStore.award(max(5, finished.actualMinutes / 2), reason: "Focus timer")
        appBlockingService.restoreAfterFocusSession()
        challengeStore.checkForCompletions(usageStore: usageStore, activityStore: activityStore, xpStore: xpStore)
        completedSession = finished
    }

    private var startCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 56, height: 56)
                Image(systemName: "timer")
                    .font(.system(size: 22))
                    .foregroundStyle(AppTheme.accentGreen)
            }

            VStack(spacing: 6) {
                Text("Build deep focus.")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Pick a length and work without distractions — no reason needed, just time.")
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

            PrimaryButton(title: "Start timer") {
                focusSessionStore.start(reason: .other, category: selectedCategory, durationMinutes: selectedDuration, kind: .timer)
                appBlockingService.liftForFocusSession()
                if let session = focusSessionStore.activeSession {
                    Task { await FocusNotificationService.scheduleEnd(at: session.endsAt, minutes: session.durationMinutes) }
                }
                selectedCategory = nil
            }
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
                    )
            }

            Text("Stay with it.")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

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
