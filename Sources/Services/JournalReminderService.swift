import Foundation
import UserNotifications

// Repeating daily reminder for the end-of-day journal. Fixed at 9 PM local time for now.
enum JournalReminderService {
    private static let identifier = "rethink.journalReminder"

    /// Returns false if notification permission was denied.
    static func enable() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Time to journal"
        content.body = "What did you solve today without AI?"
        content.sound = .default

        var time = DateComponents()
        time.hour = 21
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        return true
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
