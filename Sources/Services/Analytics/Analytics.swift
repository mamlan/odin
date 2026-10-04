import Foundation
import PostHog

// Product analytics and crash reporting, both through PostHog. Designed around what this app is:
// a journal and a mirror for how someone thinks. So:
//  - Events carry only fixed vocabulary (enum names, counts, buckets) — never anything the user
//    typed: no journal text, puzzle answers or reflection prompts, and no screen contents.
//  - No identify(): usage is under an anonymous per-install ID with person profiles off.
//  - Session replay and tap autocapture stay off; IP-based geolocation is disabled.
//  - One user-facing switch (Profile -> Privacy) turns off both analytics and crash reports.
// With no token configured (see Config/Secrets.xcconfig.example) nothing starts and every call here
// is a no-op, so builds without keys behave normally.
enum AnalyticsEvent: String {
    // Onboarding
    case onboardingStepViewed = "onboarding_step_viewed"
    case onboardingStepSkipped = "onboarding_step_skipped"
    case onboardingCompleted = "onboarding_completed"
    case onboardingDemoLoaded = "onboarding_demo_loaded"
    case permissionResult = "permission_result"

    // Core loop
    case journalEntryCreated = "journal_entry_created"
    case focusSessionEnded = "focus_session_ended"
    case aiUseLogged = "ai_use_logged"
    case thinkFirstOutcome = "think_first_outcome"
    case dailyChallengeAttempt = "daily_challenge_attempt"
    case dailyChallengeSolved = "daily_challenge_solved"
    case dailyChallengeAnswerRevealed = "daily_challenge_answer_revealed"
    case assessmentCompleted = "assessment_completed"

    // Settings / health
    case reminderChanged = "reminder_changed"
    case syncFailed = "sync_failed"
}

enum Analytics {
    private static let optOutKey = "rethink.analytics.optedOut"
    private static var isConfigured = false

    /// The user-facing preference. On by default; flipping it off also stops crash reporting.
    static var isSharingEnabled: Bool {
        !UserDefaults.standard.bool(forKey: optOutKey)
    }

    static func start() {
        guard let token = AppConfig.postHogProjectToken else { return }

        let config = PostHogConfig(projectToken: token, host: AppConfig.postHogHost ?? PostHogConfig.defaultHost)
        config.captureScreenViews = false
        config.captureApplicationLifecycleEvents = true
        config.personProfiles = .never
        config.disableGeoIp = true
        config.errorTrackingConfig.autoCapture = true
        config.optOut = !isSharingEnabled
        PostHogSDK.shared.setup(config)

        #if DEBUG
        let environment = "debug"
        #else
        let environment = "release"
        #endif
        PostHogSDK.shared.register([
            "environment": environment,
            "app_version": AppConfig.versionString,
        ])
        isConfigured = true
    }

    static func setSharingEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(!enabled, forKey: optOutKey)
        guard isConfigured else { return }
        if enabled {
            PostHogSDK.shared.optIn()
        } else {
            PostHogSDK.shared.optOut()
        }
    }

    /// `properties` must stay free of user-authored text — enum names, counts and buckets only.
    static func track(_ event: AnalyticsEvent, _ properties: [String: Any] = [:]) {
        guard isConfigured else { return }
        PostHogSDK.shared.capture(event.rawValue, properties: properties.isEmpty ? nil : properties)
    }

    /// A handled, non-fatal failure worth knowing about (crashes are captured automatically).
    static func record(_ error: Error, context: String) {
        guard isConfigured else { return }
        PostHogSDK.shared.captureException(error, properties: ["context": context])
    }

    /// Coarse length bucket so analytics can tell "wrote a lot" from "wrote a little" without
    /// ever seeing the words.
    static func lengthBucket(forWordCount words: Int) -> String {
        switch words {
        case ..<20: return "under_20"
        case ..<100: return "20_to_99"
        case ..<300: return "100_to_299"
        default: return "300_plus"
        }
    }
}
