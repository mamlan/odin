import ManagedSettings

// Handles taps on ShieldConfigurationExtension's two buttons. A Shield Action extension can't
// show its own custom UI (no text field, no multi-step flow) — but `.defer` as the response tells
// the system to bring the *main app* to the foreground instead of just closing, which is how the
// real "think it through first" flow (ThinkFirstReflectionView) gets to run. The shield stays up
// until that flow actually completes and the main app explicitly grants access — see
// AppBlockingService.grantAccessAfterReflection(). This extension itself never grants anything.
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
            completionHandler(.defer)
        case .secondaryButtonPressed, .firstSecondarySubmenuItemPressed, .secondSecondarySubmenuItemPressed, .thirdSecondarySubmenuItemPressed:
            // The shield only draws a primary and a secondary button; submenu items can't occur,
            // but closing is the safe answer if they ever do.
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }
}
