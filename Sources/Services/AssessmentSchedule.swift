import Foundation

// When the Reasoning Assessment is next due. It's meant to be taken weekly: it becomes available
// again once a full calendar week has passed, counted by day rather than by the hour you finished —
// take it Sunday evening and it's due again from Sunday morning, not Sunday evening, so the habit
// doesn't drift later each week.
enum AssessmentSchedule {
    static let intervalDays = 7

    static func isDue(lastTaken: Date?, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let lastTaken else { return true }
        return daysSince(lastTaken, now: now, calendar: calendar) >= intervalDays
    }

    /// 0 when it's due now.
    static func daysUntilDue(lastTaken: Date?, now: Date = Date(), calendar: Calendar = .current) -> Int {
        guard let lastTaken else { return 0 }
        return max(0, intervalDays - daysSince(lastTaken, now: now, calendar: calendar))
    }

    private static func daysSince(_ date: Date, now: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
    }
}
