import Foundation
import FamilyControls

// The slice of blocking state that has to survive across processes: the main app writes
// `selection` when the user picks apps in Settings, and the Monitor extension reads it when a
// threshold fires (it can't read AppBlockingService directly — separate process, separate
// memory). `shieldActiveToday` flows the other way (the extension sets it when the day's budget is
// used up). The main app also writes the focus-session end, the access-window end and whether
// guard mode is on, so the extensions and shield screens all decide from the same facts — see
// ShieldPolicy for how those combine.
enum BlockingState {
    private static let selectionKey = "rethink.blocking.selection"
    private static let shieldActiveKey = "rethink.blocking.shieldActiveToday"
    private static let shieldDayKey = "rethink.blocking.shieldDay"
    private static let monitoredMinutesKey = "rethink.blocking.monitoredMinutesToday"
    private static let monitoredMinutesDayKey = "rethink.blocking.monitoredMinutesDay"
    private static let scheduleShieldActiveKey = "rethink.blocking.scheduleShieldActive"
    private static let focusSessionEndKey = "rethink.blocking.focusSessionEnd"
    private static let accessWindowEndKey = "rethink.blocking.accessWindowEnd"
    private static let guardActiveKey = "rethink.blocking.guardActive"
    private static let guardPreferenceKey = "rethink.blocking.guardPreference"
    private static let pendingReflectionKey = "rethink.blocking.pendingReflection"
    private static let pendingReflectionTargetKey = "rethink.blocking.pendingReflectionTarget"

    static func saveSelection(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        AppGroup.defaults.set(data, forKey: selectionKey)
    }

    static func loadSelection() -> FamilyActivitySelection {
        guard let data = AppGroup.defaults.data(forKey: selectionKey),
              let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
            return FamilyActivitySelection()
        }
        return decoded
    }

    static func setShieldActiveToday(_ active: Bool, day: String) {
        AppGroup.defaults.set(active, forKey: shieldActiveKey)
        AppGroup.defaults.set(day, forKey: shieldDayKey)
    }

    static func isShieldActiveToday(day: String) -> Bool {
        guard AppGroup.defaults.string(forKey: shieldDayKey) == day else { return false }
        return AppGroup.defaults.bool(forKey: shieldActiveKey)
    }

    // Set by MonitorExtension's intervalDidStart/intervalDidEnd for a schedule activity — true
    // for exactly the duration of a scheduled protection window, independent of the calendar day
    // (a window never spans midnight, so unlike shieldActiveToday this doesn't need day-keying).
    static func setScheduleShieldActive(_ active: Bool) {
        AppGroup.defaults.set(active, forKey: scheduleShieldActiveKey)
    }

    static func isScheduleShieldActive() -> Bool {
        AppGroup.defaults.bool(forKey: scheduleShieldActiveKey)
    }

    // MARK: Focus session, access window, guard mode

    private static func date(forKey key: String) -> Date? {
        let seconds = AppGroup.defaults.double(forKey: key)
        return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    private static func set(_ date: Date?, forKey key: String) {
        if let date { AppGroup.defaults.set(date.timeIntervalSince1970, forKey: key) } else { AppGroup.defaults.removeObject(forKey: key) }
    }

    /// While a Deep Work / Think First session runs, the AI apps are blocked and nothing opens them.
    static func setFocusSessionEnd(_ date: Date?) { set(date, forKey: focusSessionEndKey) }

    /// Set after the person thinks it through: the apps are open until then.
    static func setAccessWindowEnd(_ date: Date?) { set(date, forKey: accessWindowEndKey) }

    /// True when guard mode is switched on AND apps are chosen AND Screen Time is authorized — the
    /// main app works that out (the extensions can't see authorization) and publishes it here.
    static func setGuardActive(_ active: Bool) { AppGroup.defaults.set(active, forKey: guardActiveKey) }

    /// The person's own switch for guard mode. On unless they turned it off.
    static var guardPreference: Bool {
        AppGroup.defaults.object(forKey: guardPreferenceKey) as? Bool ?? true
    }

    static func setGuardPreference(_ enabled: Bool) { AppGroup.defaults.set(enabled, forKey: guardPreferenceKey) }

    static var focusSessionEnd: Date? { date(forKey: focusSessionEndKey) }
    static var accessWindowEnd: Date? { date(forKey: accessWindowEndKey) }

    /// Everything the shield decision depends on, read fresh — both processes act on this.
    static func shieldInputs(day: String, now: Date = Date()) -> ShieldInputs {
        ShieldInputs(
            now: now,
            guardActive: AppGroup.defaults.bool(forKey: guardActiveKey),
            budgetUsedUp: isShieldActiveToday(day: day),
            scheduleActive: isScheduleShieldActive(),
            focusSessionEndsAt: focusSessionEnd,
            accessWindowEndsAt: accessWindowEnd
        )
    }

    static func currentShieldReason(day: String, now: Date = Date()) -> ShieldReason? {
        ShieldPolicy.reason(for: shieldInputs(day: day, now: now))
    }

    static func setMonitoredMinutesToday(_ minutes: Int, day: String) {
        AppGroup.defaults.set(minutes, forKey: monitoredMinutesKey)
        AppGroup.defaults.set(day, forKey: monitoredMinutesDayKey)
    }

    /// nil if today's value is from a previous day (nothing registered yet today) — distinct
    /// from 0, which would be a real, if odd, registered budget.
    static func monitoredMinutesToday(day: String) -> Int? {
        guard AppGroup.defaults.string(forKey: monitoredMinutesDayKey) == day else { return nil }
        return AppGroup.defaults.integer(forKey: monitoredMinutesKey)
    }

    /// Set by ShieldActionExtension when "Think it through" is tapped. A shield button can't open
    /// the app (iOS has no way for it to), and an extension has no UI to run the guided reflection
    /// itself — so it flags here which target triggered it, sends a notification, and closes the
    /// blocked app. When the person opens Odin (from that notification or on their own) the main
    /// app sees the flag and presents the reflection. Access is only granted once they finish it —
    /// see AppBlockingService.grantAccessWindow.
    static func recordPendingReflection(target: PendingReflectionTarget?) {
        AppGroup.defaults.set(true, forKey: pendingReflectionKey)
        if let target, let data = try? JSONEncoder().encode(target) {
            AppGroup.defaults.set(data, forKey: pendingReflectionTargetKey)
        } else {
            AppGroup.defaults.removeObject(forKey: pendingReflectionTargetKey)
        }
    }

    /// Reads and clears the pending flag (and target, if any) in one step, so it's only ever
    /// consumed once. `nil` means nothing is pending; a non-nil result with a `nil` target means
    /// a reflection is pending but which specific app/site triggered it wasn't captured.
    static func consumePendingReflection() -> PendingReflection? {
        guard AppGroup.defaults.bool(forKey: pendingReflectionKey) else { return nil }
        AppGroup.defaults.set(false, forKey: pendingReflectionKey)
        var target: PendingReflectionTarget?
        if let data = AppGroup.defaults.data(forKey: pendingReflectionTargetKey) {
            target = try? JSONDecoder().decode(PendingReflectionTarget.self, from: data)
        }
        AppGroup.defaults.removeObject(forKey: pendingReflectionTargetKey)
        return PendingReflection(target: target)
    }
}

struct PendingReflection {
    let target: PendingReflectionTarget?
}
