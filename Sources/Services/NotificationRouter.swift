import Foundation
import UserNotifications

// Where a tap on a reminder should land inside the Think tab.
enum ThinkDestination: Equatable {
    case journal
    case dailyChallenge
}

// Receives notification taps. Installed as the notification center's delegate at launch (before the
// UI exists), so a tap that cold-launches the app is held in `pending` until the router is attached.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationRouter()

    @MainActor private weak var router: TabRouter?
    @MainActor private var pending: ReminderKind?

    @MainActor
    func attach(_ router: TabRouter) {
        self.router = router
        if let pending {
            self.pending = nil
            deliver(pending)
        }
    }

    @MainActor
    private func deliver(_ kind: ReminderKind) {
        guard let router else {
            pending = kind
            return
        }
        if kind.opensAssessment {
            router.selectedTab = .profile
            router.pendingAssessment = true
        } else {
            router.selectedTab = .think
            router.pendingThinkDestination = kind.destination
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let raw = response.notification.request.content.userInfo["reminderKind"] as? String,
              let kind = ReminderKind(rawValue: raw) else { return }
        await MainActor.run { deliver(kind) }
    }

    // Reminders are meant to be seen even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
