import ManagedSettings
import ManagedSettingsUI
import UIKit

// Replaces Apple's generic gray "Time Limit Reached" screen with Rethink's own, for every
// surface the shield can appear on: a shielded app, a shielded app reached via a category, and
// a shielded website (Safari). All four share one configuration except for the title/subtitle,
// which now varies by *why* the shield is up (BlockingState.isScheduleShieldActive) — a schedule
// window and a used-up daily budget are different situations and shouldn't read the same way.
// Nothing else varies by which specific app/site was opened — ManagedSettingsStore's
// Application/WebDomain tokens carry no human-readable name Rethink could show anyway (Apple
// deliberately doesn't expose one to third-party code, to keep Family Controls privacy-preserving).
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
        let isSchedule = BlockingState.isScheduleShieldActive()
        return ShieldConfiguration(
            backgroundColor: UIColor(red: 0.039, green: 0.039, blue: 0.043, alpha: 1),
            icon: UIImage(systemName: isSchedule ? "clock.badge.checkmark" : "target"),
            title: ShieldConfiguration.Label(
                text: isSchedule ? "This is your scheduled focus time" : "Today's AI budget is used up",
                color: .white
            ),
            subtitle: ShieldConfiguration.Label(
                text: isSchedule
                    ? "Rethink is protecting this block of time. Start a focus session, or tap below for a one-time exception."
                    : "Start a focus session in Rethink, or tap below for a one-time exception.",
                color: UIColor.white.withAlphaComponent(0.65)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "I need this — continue",
                color: UIColor(red: 0.063, green: 0.129, blue: 0.059, alpha: 1)
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.545, green: 0.831, blue: 0.314, alpha: 1),
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Not now",
                color: .white
            )
        )
    }
}
