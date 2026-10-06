import ManagedSettings
import UserNotifications

// Handles taps on the shield's buttons. A shield button can't open Odin, and this extension can't
// show its own UI (no text field, no multi-step flow) — so "Think it through" does what it can:
// it flags that a reflection is waiting, sends a notification that opens Odin when tapped, and
// closes the blocked app. Odin then runs the real guided flow (ThinkFirstReflectionView) and, only
// if the person finishes it, opens the apps for a short window — see
// AppBlockingService.grantAccessWindow(). This extension itself never grants anything.
//
// `.defer` is deliberately not used: it keeps the shield showing and asks for a fresh
// configuration; it does not open the app.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, target: .application(application), completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, target: .webDomain(webDomain), completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, target: .category(category), completionHandler: completionHandler)
    }

    private func respond(to action: ShieldAction, target: PendingReflectionTarget, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            BlockingState.recordPendingReflection(target: target)
            sendOpenOdinNotification { completionHandler(.close) }
        case .secondaryButtonPressed, .firstSecondarySubmenuItemPressed, .secondSecondarySubmenuItemPressed, .thirdSecondarySubmenuItemPressed:
            // The shield only draws a primary and a secondary button; submenu items can't occur,
            // but closing is the safe answer if they ever do.
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    // Only delivered if the person allowed notifications for Odin; if not, the shield's own text
    // already tells them to open Odin themselves.
    private func sendOpenOdinNotification(completion: @escaping () -> Void) {
        let content = UNMutableNotificationContent()
        content.title = "Think it through first"
        content.body = "Tap to open Odin, work it out, then go back to your app."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "odin.shield.thinkFirst",   // a second tap replaces, rather than stacks
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request) { _ in completion() }
    }
}
