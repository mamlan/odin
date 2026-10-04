import SwiftUI

// "Focus Sessions" hub — filter pills over 4 session-starting cards (Think First, AI Blocking,
// Focus Timer, AI-Free Periods), each opening its own screen, plus a Recent Sessions list pulled
// from FocusSessionStore.history. Recent Sessions only ever shows Think First / Focus Timer
// entries — AI-Free Periods are enforced passively via a DeviceActivitySchedule with no user-
// initiated start/end, so there's no FocusSessionRecord to show for them; a known, intentional
// gap rather than a hidden one.
struct FocusView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var challengeStore: ChallengeStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var scheduleStore: FocusScheduleStore

    private enum Filter: String, CaseIterable { case all = "All", aiBlocks = "AI Blocks", thinkFirst = "Think First", custom = "Custom" }

    @State private var filter: Filter = .all
    @State private var showingLogSheet = false
    @State private var showingThinkFirst = false
    @State private var showingAIBlocking = false
    @State private var showingFocusTimer = false
    @State private var showingAIFreePeriods = false
    @State private var showingHistory = false
    @State private var completedSession: FocusSessionRecord?

    private var showsThinkFirst: Bool { filter == .all || filter == .thinkFirst }
    private var showsAIBlocking: Bool { filter == .all || filter == .aiBlocks }
    private var showsCustomCards: Bool { filter == .all || filter == .custom }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    filterPicker

                    VStack(spacing: 10) {
                        if showsThinkFirst {
                            sessionCard(
                                icon: "brain.head.profile",
                                title: "Think First",
                                description: "Pause. Think. Then use AI.",
                                metadata: thinkFirstMetadata
                            ) { showingThinkFirst = true }
                        }
                        if showsAIBlocking {
                            sessionCard(
                                icon: "nosign",
                                title: "AI Blocking",
                                description: "Temporarily block AI apps or set custom limits.",
                                metadata: aiBlockingMetadata
                            ) { showingAIBlocking = true }
                        }
                        if showsCustomCards {
                            sessionCard(
                                icon: "timer",
                                title: "Focus Timer",
                                description: "Build deep focus without distractions.",
                                metadata: "Start timer"
                            ) { showingFocusTimer = true }

                            sessionCard(
                                icon: "calendar",
                                title: "AI-Free Periods",
                                description: "Schedule no-AI time in your day.",
                                metadata: aiFreePeriodsMetadata
                            ) { showingAIFreePeriods = true }
                        }
                    }

                    recentSessionsSection

                    Button {
                        showingLogSheet = true
                    } label: {
                        Label("Log manual work", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .foregroundStyle(AppTheme.accentGreen)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.accentGreenDim)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .screenBackground()
            // Pushed, not sheeted — matches the back-chevron chrome each of these screens already
            // has, and gives the right slide-in-from-the-right / slide-back-to-the-right transition.
            .navigationDestination(isPresented: $showingThinkFirst) { ThinkFirstSessionView() }
            .navigationDestination(isPresented: $showingAIBlocking) { BlockedAppsView() }
            .navigationDestination(isPresented: $showingFocusTimer) { FocusTimerView() }
            .navigationDestination(isPresented: $showingAIFreePeriods) { FocusScheduleView() }
            .navigationDestination(isPresented: $showingHistory) { FocusHistoryView() }
            .sheet(isPresented: $showingLogSheet) { LogManualWorkSheet() }
            .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
            .onAppear(perform: refresh)
        }
    }

    private func refresh() {
        if let finished = focusSessionStore.refreshIfExpired() {
            finishSession(finished)
        }
        challengeStore.checkForCompletions(usageStore: usageStore, activityStore: activityStore, xpStore: xpStore)
    }

    private func finishSession(_ finished: FocusSessionRecord) {
        switch finished.kind {
        case .thinkFirst:
            activityStore.logFocusSessionCompleted(reason: finished.reason, minutes: finished.actualMinutes, category: finished.category)
        case .timer:
            activityStore.logDeepWorkCompleted(minutes: finished.actualMinutes, category: finished.category)
        }
        xpStore.award(max(5, finished.actualMinutes / 2), reason: finished.kind == .thinkFirst ? "Focus session" : "Focus timer")
        appBlockingService.restoreAfterFocusSession()
        completedSession = finished
    }

    private var header: some View {
        HStack {
            Text("Focus Sessions")
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            LevelBadge(xpStore: xpStore)
        }
    }

    private var filterPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Filter.allCases, id: \.self) { option in
                    Button {
                        filter = option
                    } label: {
                        Text(option.rawValue)
                            .font(.statLabel)
                            .foregroundStyle(filter == option ? AppTheme.onAccentGreen : AppTheme.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(filter == option ? AppTheme.accentGreen : AppTheme.surfaceElevated)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func sessionCard(icon: String, title: String, description: String, metadata: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .strokeBorder(AppTheme.accentGreen, lineWidth: 1.5)
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundStyle(AppTheme.accentGreen)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(description)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(metadata)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accentGreen)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }

    private var thinkFirstMetadata: String {
        let count = focusSessionStore.sessionCount(forLastDays: 7, kind: .thinkFirst)
        guard count > 0 else { return "Not used this week" }
        let avg = Int(focusSessionStore.averageSessionMinutes(forLastDays: 7, kind: .thinkFirst).rounded())
        return "\(avg) min · \(count)x this week"
    }

    private var aiBlockingMetadata: String {
        guard appBlockingService.isAuthorized, appBlockingService.hasSelection else { return "Set a time limit" }
        return "\(usageStore.settings.dailyMessageLimit) messages/day limit"
    }

    private var aiFreePeriodsMetadata: String {
        let schedule = scheduleStore.schedule
        guard schedule.isEnabled, schedule.isValid, !schedule.activeWeekdays.isEmpty else { return "Set a schedule" }
        let days = (1...7).filter { schedule.activeWeekdays.contains($0) }.map { FocusSchedule.weekdayLabel($0) }.joined(separator: " ")
        return "\(days) · \(schedule.startTimeLabel)\u{2013}\(schedule.endTimeLabel)"
    }

    private var recentSessionsSection: some View {
        let recent = focusSessionStore.recentHistory(limit: 3)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Sessions")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                if !focusSessionStore.history.isEmpty {
                    Button("View all") { showingHistory = true }
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)
                }
            }

            if recent.isEmpty {
                Text("No sessions yet — start one above.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, record in
                        recentSessionRow(record)
                        if index < recent.count - 1 {
                            Divider().overlay(AppTheme.border).padding(.leading, 46)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
            }
        }
    }

    private func recentSessionRow(_ record: FocusSessionRecord) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .strokeBorder(AppTheme.accentGreen, lineWidth: 1.5)
                    .frame(width: 34, height: 34)
                Image(systemName: record.kind == .thinkFirst ? "brain.head.profile" : "timer")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(record.kind == .thinkFirst ? "Think First Session" : "Focus Timer")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(record.actualMinutes) min · \(record.completedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(AppTheme.accentGreen)
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    FocusView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(ChallengeStore())
        .environmentObject(XPStore())
        .environmentObject(UserProfileStore())
        .environmentObject(AppBlockingService())
        .environmentObject(FocusScheduleStore())
}
