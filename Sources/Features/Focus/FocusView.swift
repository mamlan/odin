import SwiftUI

// The Focus tab: one "current session" card that starts (or shows) a Deep Work session, a few
// tools, and recent sessions. While any session runs, the AI apps are blocked.
//
// AI-Free Periods are enforced passively via DeviceActivitySchedules with no user-initiated start
// or end, so they never show up in Recent Sessions — a known, intentional gap rather than a hidden one.
struct FocusView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var challengeStore: ChallengeStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var scheduleStore: FocusScheduleStore
    @EnvironmentObject private var router: TabRouter

    // The length the big card starts, remembered between launches.
    @AppStorage("odin.deepWorkMinutes") private var deepWorkMinutes = 25
    // Optional, and picked fresh for each session so an old choice doesn't tag unrelated work.
    @State private var selectedCategory: ActivityCategory?

    @State private var showingAIFreePeriods = false
    @State private var showingHistory = false
    @State private var showingLogSheet = false
    @State private var completedSession: FocusSessionRecord?
    @State private var isVisible = false

    private var runningSession: FocusSession? {
        guard let session = focusSessionStore.activeSession, focusSessionStore.isActive else { return nil }
        return session
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    sessionCard
                    SettingsSection(title: "Tools", rows: tools)
                    recentSessionsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            // Pushed, not sheeted — matches the back-chevron chrome each of these screens already
            // has, and gives the right slide-in-from-the-right / slide-back-to-the-right transition.
            .navigationDestination(isPresented: $showingAIFreePeriods) { FocusScheduleView() }
            .navigationDestination(isPresented: $showingHistory) { FocusHistoryView() }
            .sheet(isPresented: $showingLogSheet) { LogManualWorkSheet() }
            .sheet(item: $completedSession) { SessionCompleteSheet(record: $0) }
            .onAppear {
                isVisible = true
                refresh()
            }
            .onDisappear { isVisible = false }
            .onSessionExpiry(of: focusSessionStore, isVisible: isVisible) { finishSession($0) }
        }
    }

    // MARK: Actions

    private func refresh() {
        if let finished = focusSessionStore.refreshIfExpired() {
            finishSession(finished)
        }
        challengeStore.checkForCompletions(usageStore: usageStore, activityStore: activityStore, xpStore: xpStore)
        appBlockingService.refreshShield()
    }

    private func finishSession(_ finished: FocusSessionRecord) {
        FocusSessionActions.complete(
            finished,
            usageStore: usageStore, activityStore: activityStore, challengeStore: challengeStore,
            xpStore: xpStore, appBlockingService: appBlockingService
        )
        completedSession = finished
    }

    private func startDeepWork() {
        FocusSessionActions.start(
            kind: .timer, reason: .other, category: selectedCategory, minutes: deepWorkMinutes,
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

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Focus")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Build better habits, one session at a time.")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 8)
            if usageStore.streak > 0 { streakPill }
        }
    }

    private var streakPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 13))
            Text("\(usageStore.streak) day streak")
                .scaledFont(size: 13, weight: .medium)
        }
        .foregroundStyle(AppTheme.accentGreen)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppTheme.surfaceGreenTinted)
        .overlay(Capsule().stroke(AppTheme.borderGreenTinted, lineWidth: 1))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }

    // MARK: Current session

    private var sessionCard: some View {
        VStack(spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("CURRENT SESSION")
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(AppTheme.accentGreen)
                    Text(sessionTitle)
                        .font(.system(.title2, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(sessionSubtitle)
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    sessionButton
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
                sessionRing
            }

            categoryRow

            Divider().overlay(AppTheme.borderGreenTinted)

            HStack(alignment: .top, spacing: 0) {
                durationStat
                statDivider
                aiAppsStat
                statDivider
                todayStat
            }
        }
        .cardStyle(greenTinted: true)
    }

    private var sessionTitle: String { "Deep Work" }

    private var sessionSubtitle: String {
        if runningSession == nil { return "Block distractions and stay focused." }
        return aiAppsAreSetUp ? "Your AI apps are blocked. Stay with it." : "Stay with it."
    }

    @ViewBuilder
    private var sessionButton: some View {
        if runningSession != nil {
            Button(action: endSession) {
                Text("End Session")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(AppTheme.surfaceElevated)
                    .overlay(Capsule().stroke(AppTheme.borderGreenTinted, lineWidth: 1))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        } else {
            Button(action: startDeepWork) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14))
                    Text("Start Session")
                        .font(.headline)
                }
                .foregroundStyle(AppTheme.onAccentGreen)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(AppTheme.accentGreen)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var sessionRing: some View {
        if let session = runningSession {
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                let remaining = max(0, session.endsAt.timeIntervalSince(context.date))
                let total = TimeInterval(session.durationMinutes * 60)
                ringBody(progress: total > 0 ? remaining / total : 0) {
                    Text(Self.countdown(remaining))
                        .scaledFont(size: 26, weight: .bold, design: .rounded)
                        .foregroundStyle(AppTheme.textPrimary)
                        .monospacedDigit()
                }
            }
        } else {
            ringBody(progress: 1) {
                VStack(spacing: 0) {
                    Text("\(deepWorkMinutes)")
                        .scaledFont(size: 30, weight: .bold, design: .rounded)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("min")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }

    private func ringBody<Center: View>(progress: Double, @ViewBuilder center: () -> Center) -> some View {
        ProgressRing(progress: progress, lineWidth: 10)
            .frame(width: 118, height: 118)
            .overlay(center())
    }

    private static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: Category

    // What the session is for. It's what lets a session count toward Progress's skills and effort
    // cards. Chosen before starting; during a session it only shows, and only if one was chosen.
    @ViewBuilder
    private var categoryRow: some View {
        if let session = runningSession {
            if let category = session.category {
                categoryLabel(value: category.rawValue, showsChevron: false)
            }
        } else {
            Menu {
                Picker("Category", selection: $selectedCategory) {
                    Text("None").tag(ActivityCategory?.none)
                    ForEach(ActivityCategory.allCases) { category in
                        Text(category.rawValue).tag(Optional(category))
                    }
                }
            } label: {
                categoryLabel(value: selectedCategory?.rawValue ?? "Optional", showsChevron: true)
            }
            .accessibilityHint("Choose what this session is for")
        }
    }

    private func categoryLabel(value: String, showsChevron: Bool) -> some View {
        HStack(spacing: 8) {
            Text("Working on")
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(AppTheme.textPrimary)
            if showsChevron {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.accentGreen)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(AppTheme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Stats row

    private var statDivider: some View {
        Rectangle()
            .fill(AppTheme.borderGreenTinted)
            .frame(width: 1, height: 40)
            .padding(.top, 2)
    }

    private func stat(icon: String, value: String, caption: String, captionColor: Color = AppTheme.textSecondary) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(AppTheme.accentGreen)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(caption)
                    .font(.appCaption)
                    .foregroundStyle(captionColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
    }

    // Tap to change how long Deep Work runs; locked while a session is underway.
    private var durationStat: some View {
        Menu {
            ForEach(FocusSessionActions.durationChoices, id: \.self) { minutes in
                Button("\(minutes) min") { deepWorkMinutes = minutes }
            }
        } label: {
            stat(icon: "clock", value: "\(runningSession?.durationMinutes ?? deepWorkMinutes) min", caption: "Duration")
        }
        .disabled(runningSession != nil)
        .accessibilityHint(runningSession == nil ? "Choose how long the session runs" : "")
    }

    private var aiAppsAreSetUp: Bool { appBlockingService.isAuthorized && appBlockingService.hasSelection }

    // What the apps are doing right now, not just whether they've been set up.
    private var aiAppsState: String {
        switch appBlockingService.shieldReason {
        case .focusSession, .budgetUsedUp, .scheduledFocus: return "Blocked"
        case .guarded: return "Think first"
        case nil: return "Open"
        }
    }

    @ViewBuilder
    private var aiAppsStat: some View {
        if aiAppsAreSetUp {
            stat(icon: "iphone", value: "AI apps", caption: aiAppsState)
        } else {
            // Nothing to block until Screen Time access and apps are set up in Profile.
            Button { router.selectedTab = .profile } label: {
                stat(icon: "iphone", value: "AI apps", caption: "Not set up", captionColor: AppTheme.accentYellow)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Profile to choose your AI apps")
        }
    }

    private var todayStat: some View {
        stat(
            icon: "scope",
            value: usageStore.isMeasuring ? "No limits" : "\(usageStore.remaining) left",
            caption: "Today"
        )
    }

    // MARK: Tools

    private var tools: [SettingsRowItem] {
        [
            SettingsRowItem(icon: "calendar", title: "AI-Free Periods", subtitle: aiFreePeriodsSubtitle) {
                showingAIFreePeriods = true
            },
            SettingsRowItem(icon: "square.and.pencil", title: "Log Manual Work", subtitle: "Record work you did without AI") {
                showingLogSheet = true
            },
        ]
    }

    private var aiFreePeriodsSubtitle: String {
        let schedule = scheduleStore.schedule
        guard schedule.isEnabled, schedule.isValid, !schedule.activeWeekdays.isEmpty else { return "Schedule no-AI time in your day" }
        let days = (1...7).filter { schedule.activeWeekdays.contains($0) }.map { FocusSchedule.weekdayLabel($0) }.joined(separator: " ")
        return "\(days) \u{00B7} \(schedule.startTimeLabel)\u{2013}\(schedule.endTimeLabel)"
    }

    // MARK: Recent sessions

    private var recentSessionsSection: some View {
        let recent = focusSessionStore.recentHistory(limit: 3)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel("Recent Sessions")
                Spacer()
                if !focusSessionStore.history.isEmpty {
                    Button { showingHistory = true } label: {
                        HStack(spacing: 4) {
                            Text("View all")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 4)
                }
            }

            if recent.isEmpty {
                Text("No sessions yet \u{2014} start one above.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, record in
                        recentSessionRow(record)
                        if index < recent.count - 1 {
                            Divider().overlay(Color.white.opacity(0.07)).padding(.leading, 62)
                        }
                    }
                }
                .background(AppTheme.surfaceElevated)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppTheme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func recentSessionRow(_ record: FocusSessionRecord) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "timer")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(AppTheme.accentGreen)
                .frame(width: 34, height: 34)
                .overlay(Circle().stroke(AppTheme.accentGreen, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Focus Session")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(record.actualMinutes) min \u{00B7} \(record.completedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            // Ending early still counts, but only a finished session gets the full check.
            Image(systemName: record.wasFullyCompleted ? "checkmark.circle.fill" : "minus.circle")
                .font(.system(size: 22))
                .foregroundStyle(record.wasFullyCompleted ? AppTheme.accentGreen : AppTheme.textTertiary)
                .accessibilityLabel(record.wasFullyCompleted ? "Completed" : "Ended early")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// A session ending while its screen is open: finish it right then, instead of waiting for the
// person to leave and come back. Only the screen that's actually showing does it, so the
// "session complete" sheet appears on the screen they're looking at.
extension View {
    @MainActor
    func onSessionExpiry(of store: FocusSessionStore, isVisible: Bool, perform: @escaping (FocusSessionRecord) -> Void) -> some View {
        task(id: ExpiryKey(sessionID: store.activeSession?.id, isVisible: isVisible)) { @MainActor in
            guard isVisible, let session = store.activeSession else { return }
            let wait = session.endsAt.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000) + 300_000_000) }
            guard !Task.isCancelled, let finished = store.refreshIfExpired() else { return }
            perform(finished)
        }
    }
}

private struct ExpiryKey: Equatable {
    let sessionID: UUID?
    let isVisible: Bool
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
        .environmentObject(TabRouter())
}
