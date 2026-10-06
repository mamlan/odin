import ManagedSettings
import ManagedSettingsUI
import UIKit

// Replaces Apple's generic gray block screen with Odin's own, for every surface the shield can
// appear on: a shielded app, a shielded app reached via a category, and a shielded website
// (Safari). All four share one configuration. What it says depends on *why* the shield is up
// (ShieldPolicy): guarded by default ("Think first"), today's budget used up, a scheduled AI-free
// period, or a running focus session (which offers no way around it). Nothing varies by which
// app or site was opened — Application/WebDomain tokens carry no human-readable name Odin could
// show anyway (Apple deliberately doesn't expose one to third-party code).
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        Self.configuration
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        Self.configuration
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        Self.configuration
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        Self.configuration
    }

    private static var configuration: ShieldConfiguration {
        // The shield can briefly outlive its reason (an access window that just ended and hasn't
        // been re-applied yet); the guarded wording is the safe default then.
        let reason = BlockingState.currentShieldReason(day: AppBlockingConstants.todayKey()) ?? .guarded
        let copy = ShieldCopy.make(for: reason)

        let background = UIColor(red: 0.031, green: 0.031, blue: 0.035, alpha: 1)
        let green = UIColor(red: 0.133, green: 0.851, blue: 0.478, alpha: 1)
        let onGreen = UIColor(red: 0.024, green: 0.067, blue: 0.043, alpha: 1)

        let icon: String
        switch reason {
        case .focusSession: icon = "timer"
        case .budgetUsedUp: icon = "hourglass"
        case .scheduledFocus: icon = "clock.badge.checkmark"
        case .guarded: icon = "brain"
        }

        return ShieldConfiguration(
            backgroundColor: background,
            icon: UIImage(systemName: icon)?.withTintColor(green, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: copy.title, color: .white),
            subtitle: ShieldConfiguration.Label(text: copy.subtitle, color: UIColor.white.withAlphaComponent(0.65)),
            primaryButtonLabel: copy.primaryButton.map { ShieldConfiguration.Label(text: $0, color: onGreen) },
            primaryButtonBackgroundColor: green,
            secondaryButtonLabel: ShieldConfiguration.Label(text: copy.secondaryButton, color: .white)
        )
    }
}
