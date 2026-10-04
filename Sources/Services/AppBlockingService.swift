import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

// Real Screen Time enforcement, split across two processes that both act on the same named
// ManagedSettingsStore: this main-app service (immediate, foreground actions — picking apps,
// authorizing, lifting/restoring the shield around a focus session) and MonitorExtension (a
// separate DeviceActivityMonitor process that applies the shield once today's time budget is
// used up, even if Rethink is never opened). They coordinate through BlockingState, the one
// piece of state stored in the shared App Group.
//
// iOS's Screen Time API has no concept of "messages sent" — DeviceActivityEvent thresholds are
// measured in foreground TIME on the selected apps, not message counts. `minutesPerMessage`
// converts UsageStore's message-based daily limit into an enforceable time budget using the same
// estimate UsageStore already uses for "time saved" elsewhere — an approximation, and the honest
// ceiling on how precisely a message-count product concept can ever map onto Apple's time-based
// blocking primitive.
//
// Family Controls entitlement is enabled (see RethinkApp.entitlements) — requestAuthorization()
// now actually prompts for real Screen Time access rather than reporting .notDetermined/.denied
// unconditionally.
@MainActor
final class AppBlockingService: ObservableObject {
    static let minutesPerMessage = 2

    @Published private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    @Published var selection: FamilyActivitySelection = BlockingState.loadSelection() {
        didSet { BlockingState.saveSelection(selection) }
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

    var isShieldActiveToday: Bool {
        BlockingState.isShieldActiveToday(day: AppBlockingConstants.todayKey())
    }

    init() {
        authorizationStatus = center.authorizationStatus
    }

    func requestAuthorization() async {
        do {
            try await center.requestAuthorization(for: .individual)
        } catch {
            // Denied, or the entitlement isn't in this build's provisioning profile yet —
            // authorizationStatus below reflects whichever it was; callers check that, not this.
        }
        authorizationStatus = center.authorizationStatus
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
    }

    func stopMonitoring() {
        deviceActivityCenter.stopMonitoring([AppBlockingConstants.activityName])
        clearShield()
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

    /// Applies or clears the shield to match the current union of reasons (over budget today,
    /// or inside a scheduled window) — the single place both `applyFocusSchedule` and the
    /// message-limit path funnel through, so neither one can clobber a shield the other still
    /// justifies.
    private func recomputeShield() {
        if BlockingState.shouldShieldBeActive(day: AppBlockingConstants.todayKey()) {
            applyShield()
        } else {
            clearShield()
        }
    }

    /// Immediate, foreground action — lifts the shield the instant a focus session starts,
    /// rather than waiting on any DeviceActivity callback.
    func liftForFocusSession() {
        clearShield()
    }

    /// Called when a focus session ends. Only re-shields if a shield was already warranted
    /// before the session started — either the daily budget was used up, or the session ran
    /// into a scheduled protection window — a focus session shouldn't itself cause a shield
    /// that wasn't otherwise warranted.
    func restoreAfterFocusSession() {
        recomputeShield()
    }

    /// An override grants extra unshielded time for the rest of today — extends whatever's
    /// currently registered rather than replacing it, and clears any shield already applied.
    func extendForOverride(extraMinutes: Int) {
        let today = AppBlockingConstants.todayKey()
        let currentBudget = BlockingState.monitoredMinutesToday(day: today) ?? 0
        clearShield()
        startMonitoring(dailyLimitMinutes: currentBudget + extraMinutes)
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
    /// block screen's "I need this" was tapped and deferred here instead of granting access
    /// itself (see ShieldActionExtension). The caller presents ThinkFirstReflectionView; access
    /// is granted only if that flow actually completes, via grantAccessAfterReflection() below.
    func consumePendingReflection() -> PendingReflection? {
        BlockingState.consumePendingReflection()
    }

    /// Called only after ThinkFirstReflectionView's prompts are completed and the person chooses
    /// to continue — clears both shield reasons for the rest of today. Neither the message-limit
    /// schedule nor a weekday schedule will fire another `intervalDidStart` until their next
    /// natural occurrence (tomorrow / next week), so this reads as "you thought about it, you
    /// have access for now" rather than being re-shielded moments later.
    func grantAccessAfterReflection() {
        BlockingState.setShieldActiveToday(false, day: AppBlockingConstants.todayKey())
        BlockingState.setScheduleShieldActive(false)
        clearShield()
    }
}
