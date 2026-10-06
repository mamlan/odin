import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

// Real Screen Time enforcement, split across two processes that both act on the same named
// ManagedSettingsStore: this main-app service (immediate, foreground actions — picking apps,
// authorizing, starting a focus session, opening an access window) and MonitorExtension (a
// separate DeviceActivityMonitor process that reacts when the day's time budget is used up or an
// access window ends, even if Odin is never opened). They coordinate through BlockingState, the
// state stored in the shared App Group, and decide what to do via ShieldPolicy.
//
// The model: with Screen Time access and apps chosen, the AI apps are "guarded" — opening one shows
// a shield that asks you to think it through first. Doing so (in Odin) opens them for a short access
// window, after which the shield returns. A focus session blocks them outright, and so does using
// up the day's budget.
//
// iOS's Screen Time API has no concept of "messages sent" — DeviceActivityEvent thresholds are
// measured in foreground TIME on the selected apps, not message counts. `minutesPerMessage`
// converts UsageStore's message-based daily limit into an enforceable time budget using the same
// estimate UsageStore already uses for "time saved" elsewhere — an approximation, and the honest
// ceiling on how precisely a message-count product concept can ever map onto Apple's time-based
// blocking primitive.
//
// Family Controls entitlement is enabled (see OdinApp.entitlements) — requestAuthorization()
// now actually prompts for real Screen Time access rather than reporting .notDetermined/.denied
// unconditionally.
@MainActor
final class AppBlockingService: ObservableObject {
    static let minutesPerMessage = 2

    @Published private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var selection: FamilyActivitySelection = BlockingState.loadSelection() {
        didSet { BlockingState.saveSelection(selection) }
    }
    /// Why the AI apps are shielded right now, or nil if they're open. Views read this.
    @Published private(set) var shieldReason: ShieldReason?
    /// The person's own switch: ask me to think first when I open these apps. On by default.
    @Published var guardEnabled: Bool = BlockingState.guardPreference {
        didSet {
            BlockingState.setGuardPreference(guardEnabled)
            refreshShield()
        }
    }

    private let store = ManagedSettingsStore(named: AppBlockingConstants.storeName)
    private let center = AuthorizationCenter.shared
    private let deviceActivityCenter = DeviceActivityCenter()

    var isAuthorized: Bool { authorizationStatus == .approved }
    // webDomainTokens covers AI sites reached through Safari (chatgpt.com, claude.ai, ...) —
    // native-app shielding alone misses that path entirely. The picker only offers domains
    // already in Safari history, so this stays empty until the person has actually visited one.
    var hasSelection: Bool {
        !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty || !selection.webDomainTokens.isEmpty
    }

    var isShieldUp: Bool { shieldReason != nil }

    /// True once today's time budget has been used up (set by the Monitor extension).
    var isBudgetUsedUp: Bool {
        BlockingState.isShieldActiveToday(day: AppBlockingConstants.todayKey())
    }

    /// While a focus session runs the apps can't be opened at all.
    var isFocusSessionBlocking: Bool {
        if case .focusSession = shieldReason { return true }
        return false
    }

    init() {
        authorizationStatus = center.authorizationStatus
        refreshShield()
    }

    func requestAuthorization() async {
        do {
            try await center.requestAuthorization(for: .individual)
        } catch {
            // Denied, or the entitlement isn't in this build's provisioning profile yet —
            // authorizationStatus below reflects whichever it was; callers check that, not this.
        }
        authorizationStatus = center.authorizationStatus
        refreshShield()
    }

    /// Brings the real shield in line with the current facts. Safe to call any time, and called on
    /// launch and every return to the foreground — that's what puts a shield back when an access
    /// window or focus session has ended while Odin was closed.
    func refreshShield() {
        authorizationStatus = center.authorizationStatus
        BlockingState.setGuardActive(guardEnabled && isAuthorized && hasSelection)
        recomputeShield()
    }

    /// Registers (or re-registers) today's schedule + threshold event. Call whenever the
    /// selected apps or the daily message limit change — DeviceActivityCenter has no "update,"
    /// only "start" again with new parameters, which replaces the previous registration.
    func startMonitoring(dailyLimitMinutes: Int) {
        guard isAuthorized, hasSelection else { return }

        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )
        let minutes = max(1, dailyLimitMinutes)
        let event = DeviceActivityEvent(
            applications: selection.applicationTokens,
            categories: selection.categoryTokens,
            webDomains: selection.webDomainTokens,
            threshold: DateComponents(minute: minutes)
        )

        do {
            try deviceActivityCenter.startMonitoring(
                AppBlockingConstants.activityName,
                during: schedule,
                events: [AppBlockingConstants.eventName: event]
            )
            BlockingState.setMonitoredMinutesToday(minutes, day: AppBlockingConstants.todayKey())
        } catch {
            // Registration failed — commonly means the entitlement isn't in this build yet.
            // Nothing else to do here beyond what authorizationStatus already communicates.
        }
        refreshShield()
    }

    func stopMonitoring() {
        deviceActivityCenter.stopMonitoring([AppBlockingConstants.activityName])
        refreshShield()
    }

    /// Registers (or replaces) a recurring per-weekday shield window — one DeviceActivitySchedule
    /// per active weekday, since a single schedule has no day-of-week filter. Always stops every
    /// previously-registered weekday first so toggling a day off, or disabling the schedule
    /// entirely, doesn't leave a stale registration still firing.
    func applyFocusSchedule(_ schedule: FocusSchedule) {
        deviceActivityCenter.stopMonitoring(AppBlockingConstants.allScheduleActivityNames)

        guard schedule.isEnabled, schedule.isValid, isAuthorized, hasSelection else {
            BlockingState.setScheduleShieldActive(false)
            recomputeShield()
            return
        }

        for weekday in schedule.activeWeekdays {
            let activitySchedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: schedule.startHour, minute: schedule.startMinute, weekday: weekday),
                intervalEnd: DateComponents(hour: schedule.endHour, minute: schedule.endMinute, weekday: weekday),
                repeats: true
            )
            try? deviceActivityCenter.startMonitoring(
                AppBlockingConstants.scheduleActivityName(forWeekday: weekday),
                during: activitySchedule
            )
        }

        // Registration alone doesn't guarantee an immediate callback if "now" already falls
        // inside the window — reflect that state directly rather than waiting on the OS.
        BlockingState.setScheduleShieldActive(schedule.isActiveNow())
        recomputeShield()
    }

    func stopFocusSchedule() {
        deviceActivityCenter.stopMonitoring(AppBlockingConstants.allScheduleActivityNames)
        BlockingState.setScheduleShieldActive(false)
        recomputeShield()
    }

    /// Applies or clears the shield to match what ShieldPolicy says right now — the single place
    /// every path funnels through, so none of them can clobber a shield another still justifies.
    private func recomputeShield() {
        let reason = BlockingState.currentShieldReason(day: AppBlockingConstants.todayKey())
        if reason != nil { applyShield() } else { clearShield() }
        if shieldReason != reason { shieldReason = reason }
    }

    // MARK: Focus sessions

    /// A focus session (Deep Work or Think First) blocks the AI apps until it ends, and nothing can
    /// open them in the meantime — it also closes any access window that was open.
    func beginFocusSession(until end: Date) {
        BlockingState.setFocusSessionEnd(end)
        BlockingState.setAccessWindowEnd(nil)
        deviceActivityCenter.stopMonitoring([AppBlockingConstants.accessWindowName])
        recomputeShield()
    }

    /// Called when a session ends. The apps go back to whatever they were before — normally
    /// guarded — a session doesn't itself leave them open.
    func endFocusSession() {
        BlockingState.setFocusSessionEnd(nil)
        recomputeShield()
    }

    // MARK: Access windows

    /// Opens the AI apps for `AIAccessGate.accessWindowMinutes` and arranges for the shield to come
    /// back afterward, even if Odin is closed. Returns false if that couldn't be arranged — in that
    /// case nothing is opened, because an access window that never closes would defeat the point.
    @discardableResult
    func grantAccessWindow() -> Bool {
        // Nothing to open if nothing is shielded; not an error.
        guard isAuthorized, hasSelection else { return true }
        // A focus session can't be talked out of.
        if case .focusSession = shieldReason { return false }

        let calendar = Calendar.current
        let now = Date()
        let start = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let opens = AIAccessGate.accessWindowMinutes
        // The registered schedule runs one minute past the advertised window so it's never shorter
        // than DeviceActivity's 15-minute minimum.
        guard let scheduleEnd = calendar.date(byAdding: .minute, value: opens + 1, to: start),
              let windowEnd = calendar.date(byAdding: .minute, value: opens, to: start) else { return false }

        let fields: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute]
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(fields, from: start),
            intervalEnd: calendar.dateComponents(fields, from: scheduleEnd),
            repeats: false
        )
        deviceActivityCenter.stopMonitoring([AppBlockingConstants.accessWindowName])
        do {
            try deviceActivityCenter.startMonitoring(AppBlockingConstants.accessWindowName, during: schedule)
        } catch {
            return false
        }

        BlockingState.setAccessWindowEnd(windowEnd)
        recomputeShield()
        return true
    }

    /// When the current access window closes, if one is open.
    var accessWindowEnd: Date? {
        guard let end = BlockingState.accessWindowEnd, end > Date() else { return nil }
        return end
    }

    /// An override grants extra budget for the rest of today and opens the apps for a window.
    func extendForOverride(extraMinutes: Int) {
        let today = AppBlockingConstants.todayKey()
        let currentBudget = BlockingState.monitoredMinutesToday(day: today) ?? 0
        BlockingState.setShieldActiveToday(false, day: today)
        startMonitoring(dailyLimitMinutes: currentBudget + extraMinutes)
        grantAccessWindow()
    }

    private func applyShield() {
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil
            : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }

    private func clearShield() {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
    }

    /// Checked on every foreground (see RootTabView's scenePhase handling) — non-nil means the
    /// shield's "Think it through" was tapped (see ShieldActionExtension). The caller presents
    /// ThinkFirstReflectionView; access is granted only if that flow actually completes, via
    /// grantAccessWindow() above.
    func consumePendingReflection() -> PendingReflection? {
        BlockingState.consumePendingReflection()
    }
}
