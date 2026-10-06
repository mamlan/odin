import Foundation
import ManagedSettings
import DeviceActivity

// Shared between the main app and the Monitor extension (both need to name the exact same
// store/schedule/event to act on each other's state) — see AppGroup.swift for why this has to
// live in both targets rather than just the main app.
enum AppBlockingConstants {
    static let storeName = ManagedSettingsStore.Name("aiAppsShield")
    static let activityName = DeviceActivityName("dailyAIUsage")
    static let eventName = DeviceActivityEvent.Name("aiUsageThreshold")
    // A one-off schedule that exists only to get woken up when an access window ends, so the
    // shield can come back even if Odin is closed.
    static let accessWindowName = DeviceActivityName("aiAccessWindow")

    // One DeviceActivityName per weekday (1 = Sunday ... 7 = Saturday, matching
    // DateComponents.weekday) — Apple's DeviceActivitySchedule has no day-of-week filter on a
    // single registration, so a recurring "weekdays 9-5" window means registering up to 7
    // separate schedules, one per active day, each repeating weekly at that weekday's start/end.
    private static let scheduleActivityPrefix = "focusSchedule-"

    static func scheduleActivityName(forWeekday weekday: Int) -> DeviceActivityName {
        DeviceActivityName("\(scheduleActivityPrefix)\(weekday)")
    }

    static let allScheduleActivityNames: [DeviceActivityName] = (1...7).map(scheduleActivityName(forWeekday:))

    static func isScheduleActivity(_ name: DeviceActivityName) -> Bool {
        name.rawValue.hasPrefix(scheduleActivityPrefix)
    }

    // Deliberately not UsageStore.dayKey — pulling in UsageStore (and its whole @MainActor,
    // SwiftUI-adjacent dependency graph) into a small non-UI extension target for one date
    // formatter isn't worth the coupling.
    static func todayKey(date: Date = Date(), calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
