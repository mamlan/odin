import DeviceActivity
import FamilyControls
import ManagedSettings

// The one piece of enforcement that works even if Odin is never opened that day — iOS
// launches this extension in the background to react to the schedule/event
// AppBlockingService registers from the main app (the daily budget running out, an AI-free
// period starting or ending, an access window ending). Everything else (starting a focus
// session, applying the shield the moment Settings change) happens directly from the main app
// via the same named ManagedSettingsStore; this only handles what the main app can't be there for.
final class MonitorExtension: DeviceActivityMonitor {
    private let store = ManagedSettingsStore(named: AppBlockingConstants.storeName)

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)

        if activity == AppBlockingConstants.activityName {
            // New day for the daily-limit schedule — reset its flag, but only actually clear the
            // shield if a scheduled protection window isn't independently still active; either
            // reason alone is enough to keep it up.
            BlockingState.setShieldActiveToday(false, day: AppBlockingConstants.todayKey())
            applyOrClearShield()
            return
        }

        guard AppBlockingConstants.isScheduleActivity(activity) else { return }
        BlockingState.setScheduleShieldActive(true)
        applyOrClearShield()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)

        if activity == AppBlockingConstants.accessWindowName {
            // The window earned by thinking it through is over — bring the shield back.
            BlockingState.setAccessWindowEnd(nil)
            applyOrClearShield()
            return
        }

        guard AppBlockingConstants.isScheduleActivity(activity) else { return }
        BlockingState.setScheduleShieldActive(false)
        applyOrClearShield()
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard activity == AppBlockingConstants.activityName, event == AppBlockingConstants.eventName else { return }
        BlockingState.setShieldActiveToday(true, day: AppBlockingConstants.todayKey())
        applyOrClearShield()
    }

    /// Applies or clears against everything that can justify a shield (see ShieldPolicy) rather
    /// than just the single event that fired, so e.g. a schedule window ending doesn't lift a
    /// shield the daily limit still justifies.
    private func applyOrClearShield() {
        guard BlockingState.currentShieldReason(day: AppBlockingConstants.todayKey()) != nil else {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
            store.shield.webDomains = nil
            return
        }
        let selection = BlockingState.loadSelection()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil
            : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }
}
