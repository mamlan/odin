import Foundation
import UserNotifications

// Local notification for the end of a focus session. Permission is requested lazily on the first
// session start rather than at launch, so the prompt has context.
enum FocusNotificationService {
    private static let identifier = "rethink.focusSessionEnd"

    static func scheduleEnd(at date: Date) async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = "Focus session complete"
        content.body = "Nice work — your 60 minutes are up."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
