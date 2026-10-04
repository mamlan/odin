import Foundation
import FamilyControls

// The slice of blocking state that has to survive across processes: the main app writes
// `selection` when the user picks apps in Settings, and the Monitor extension reads it when a
// threshold fires (it can't read AppBlockingService directly — separate process, separate
// memory). `shieldActiveToday`/`monitoredMinutesToday` flow the other way: the extension sets the
// former so the main app knows whether ending a focus session should re-shield; the main app
// tracks the latter itself so extendForOverride(_:) knows what to add to.
enum BlockingState {
    private static let selectionKey = "rethink.blocking.selection"
    private static let shieldActiveKey = "rethink.blocking.shieldActiveToday"
    private static let shieldDayKey = "rethink.blocking.shieldDay"
    private static let monitoredMinutesKey = "rethink.blocking.monitoredMinutesToday"
    private static let monitoredMinutesDayKey = "rethink.blocking.monitoredMinutesDay"
    private static let scheduleShieldActiveKey = "rethink.blocking.scheduleShieldActive"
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

    /// Two independent reasons a shield can be warranted — over the daily message budget, or
    /// inside a scheduled protection window. Either one alone is enough; both processes
    /// (AppBlockingService and MonitorExtension) apply/clear against this union so ending one
    /// reason doesn't clear a shield the other reason still justifies.
    static func shouldShieldBeActive(day: String) -> Bool {
        isShieldActiveToday(day: day) || isScheduleShieldActive()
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

    /// Set by ShieldActionExtension when "I need this" is tapped — a Shield Action extension has
    /// no custom UI of its own to run the real guided-reflection flow, so instead of granting
    /// access itself it responds `.defer`, which brings the main app to the foreground, and flags
    /// here which target (if any) triggered it so the main app knows to present that flow. Access
    /// is only actually granted once the person completes it — see AppBlockingService.grantAccessAfterReflection.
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
