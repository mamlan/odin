import Foundation
import UserNotifications

// The nudge that arrives as the AI apps close again, asking how it went. It only uses a permission
// already given: heading off to an AI app is no moment to ask for one.
enum FollowUpNotificationService {
    static let userInfoKey = "aiFollowUp"

    private static func identifier(_ id: UUID) -> String { "rethink.aiFollowUp.\(id.uuidString)" }

    static func schedule(_ followUp: AIFollowUp) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let content = UNMutableNotificationContent()
        content.title = "How did it go?"
        content.body = "Was your guess right? Take a moment to note what you learned."
        content.sound = .default
        content.userInfo = [userInfoKey: true]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, followUp.dueAt.timeIntervalSinceNow), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifier(followUp.id), content: content, trigger: trigger))
    }

    static func cancel(_ id: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier(id)])
        center.removeDeliveredNotifications(withIdentifiers: [identifier(id)])
    }
}
