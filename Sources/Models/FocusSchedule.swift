import Foundation

// A recurring time window, per weekday, during which selected AI apps stay shielded regardless
// of the daily message count — distinct from UsageStore's limit-based shielding, which only
// kicks in once the day's budget is used up. `weekday` follows Calendar.Component.weekday's
// convention (1 = Sunday ... 7 = Saturday) so it lines up directly with DateComponents(weekday:)
// when AppBlockingService registers the DeviceActivitySchedule.
struct FocusSchedule: Codable, Equatable {
    var isEnabled: Bool = false
    var activeWeekdays: Set<Int> = [2, 3, 4, 5, 6]
    var startHour: Int = 9
    var startMinute: Int = 0
    var endHour: Int = 17
    var endMinute: Int = 0

    var startTimeLabel: String { Self.formattedTime(hour: startHour, minute: startMinute) }
    var endTimeLabel: String { Self.formattedTime(hour: endHour, minute: endMinute) }

    // Window must have positive length within a single day — an end time at or before the start
    // time (e.g. an overnight window) isn't supported by the per-weekday registration scheme
    // AppBlockingService uses, so the UI shouldn't let this state be saved.
    var isValid: Bool {
        (endHour, endMinute) > (startHour, startMinute)
    }

    /// Whether the current moment falls inside this schedule's window — used to reflect shield
    /// state immediately on save, since registering a DeviceActivitySchedule isn't guaranteed to
    /// fire `intervalDidStart` right away just because "now" already happens to be inside it.
    func isActiveNow(date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard isEnabled, isValid else { return false }
        let weekday = calendar.component(.weekday, from: date)
        guard activeWeekdays.contains(weekday) else { return false }
        let minutesNow = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        let startMinutes = startHour * 60 + startMinute
        let endMinutes = endHour * 60 + endMinute
        return minutesNow >= startMinutes && minutesNow < endMinutes
    }

    static func weekdayLabel(_ weekday: Int) -> String {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        guard weekday >= 1, weekday <= symbols.count else { return "" }
        return symbols[weekday - 1]
    }

    static func weekdayFullName(_ weekday: Int) -> String {
        let symbols = Calendar.current.weekdaySymbols
        guard weekday >= 1, weekday <= symbols.count else { return "" }
        return symbols[weekday - 1]
    }

    private static func formattedTime(hour: Int, minute: Int) -> String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        guard let date = Calendar.current.date(from: components) else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}
