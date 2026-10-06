import Foundation
import UserNotifications

// The three reminders Odin can send. Each is a repeating local notification the user can switch
// on or off and move to a time that suits them. Kept per-device on purpose (not synced): whether a
// phone may show notifications is a device-level permission, so a reminder enabled on one device
// shouldn't silently try to fire on another.
enum ReminderKind: String, CaseIterable, Codable, Identifiable {
    case morningJournal
    case eveningReflection
    case dailyChallenge
    case weeklyAssessment

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morningJournal: return "Morning journal"
        case .eveningReflection: return "Evening reflection"
        case .dailyChallenge: return "Daily Challenge"
        case .weeklyAssessment: return "Weekly reasoning check"
        }
    }

    var detail: String {
        switch self {
        case .morningJournal: return "Start the day by writing down what\u{2019}s on your mind"
        case .eveningReflection: return "Look back on what you figured out today"
        case .dailyChallenge: return "A nudge to try today\u{2019}s puzzle without AI"
        case .weeklyAssessment: return "Every Sunday \u{2014} a short check on how your reasoning is developing"
        }
    }

    var iconName: String {
        switch self {
        case .morningJournal: return "sunrise"
        case .eveningReflection: return "moon.stars"
        case .dailyChallenge: return "puzzlepiece"
        case .weeklyAssessment: return "brain"
        }
    }

    var defaultTime: (hour: Int, minute: Int) {
        switch self {
        case .morningJournal: return (8, 30)
        case .eveningReflection: return (21, 0)
        case .dailyChallenge: return (12, 30)
        case .weeklyAssessment: return (10, 0)
        }
    }

    /// Calendar weekday (1 = Sunday) for reminders that repeat weekly; nil repeats daily.
    var weekday: Int? { self == .weeklyAssessment ? 1 : nil }

    var notificationTitle: String {
        switch self {
        case .morningJournal: return "Morning thought"
        case .eveningReflection: return "Daily reflection"
        case .dailyChallenge: return "Daily Challenge"
        case .weeklyAssessment: return "Weekly reasoning check"
        }
    }

    var notificationBody: String {
        switch self {
        case .morningJournal: return "What\u{2019}s one thing you want to think through today?"
        case .eveningReflection: return "What did you figure out today without AI?"
        case .dailyChallenge: return "Today\u{2019}s puzzle is ready. Can you solve it without AI?"
        case .weeklyAssessment: return "A couple of minutes to see how your thinking is developing."
        }
    }

    /// The weekly check opens the assessment (in Profile) rather than a spot in the Think tab.
    var opensAssessment: Bool { self == .weeklyAssessment }

    // Where tapping the notification should land inside the Think tab.
    var destination: ThinkDestination {
        self == .dailyChallenge ? .dailyChallenge : .journal
    }

    fileprivate var identifier: String { "rethink.reminder.\(rawValue)" }
}

@MainActor
final class ReminderStore: ObservableObject {
    struct Setting: Codable, Equatable {
        var isEnabled: Bool
        var hour: Int
        var minute: Int
    }

    @Published private(set) var settings: [String: Setting]
    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let defaults: UserDefaults
    private let center = UNUserNotificationCenter.current()
    private static let key = "rethink.reminders.v1"
    private static let legacyJournalReminderIdentifier = "rethink.journalReminder"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([String: Setting].self, from: data) {
            settings = decoded
        } else {
            // First launch of this version: carry over the old single "journal reminder" (a fixed
            // 9 PM nudge) as the evening reflection, so existing users keep what they had.
            var initial: [String: Setting] = [:]
            if Self.legacyJournalReminderWasEnabled(in: defaults) {
                initial[ReminderKind.eveningReflection.rawValue] = Setting(isEnabled: true, hour: 21, minute: 0)
            }
            settings = initial
            // Persist right away so the carry-over happens exactly once, even though the old flag
            // disappears from the profile the next time it saves.
            persist()
        }
    }

    private static func legacyJournalReminderWasEnabled(in defaults: UserDefaults) -> Bool {
        guard let data = defaults.data(forKey: "rethink.userProfile"),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return object["journalReminderEnabled"] as? Bool ?? false
    }

    func setting(for kind: ReminderKind) -> Setting {
        settings[kind.rawValue] ?? Setting(isEnabled: false, hour: kind.defaultTime.hour, minute: kind.defaultTime.minute)
    }

    func isEnabled(_ kind: ReminderKind) -> Bool { setting(for: kind).isEnabled }

    /// Date for a time picker, today at the reminder's hour/minute.
    func time(for kind: ReminderKind) -> Date {
        let setting = setting(for: kind)
        return Calendar.current.date(bySettingHour: setting.hour, minute: setting.minute, second: 0, of: Date()) ?? Date()
    }

    /// Returns false if turning it on was refused by the system permission prompt.
    @discardableResult
    func setEnabled(_ enabled: Bool, for kind: ReminderKind) async -> Bool {
        if enabled {
            guard await requestAuthorizationIfNeeded() else { return false }
        }
        var updated = setting(for: kind)
        updated.isEnabled = enabled
        settings[kind.rawValue] = updated
        persist()
        await schedule(kind)
        Analytics.track(.reminderChanged, ["kind": kind.rawValue, "enabled": enabled])
        return true
    }

    func setTime(_ date: Date, for kind: ReminderKind) async {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        var updated = setting(for: kind)
        updated.hour = components.hour ?? updated.hour
        updated.minute = components.minute ?? updated.minute
        settings[kind.rawValue] = updated
        persist()
        await schedule(kind)
    }

    /// Onboarding's single "Allow Notifications": the morning and evening journaling nudges and the
    /// weekly reasoning check. The Daily Challenge reminder stays off until the user chooses it.
    @discardableResult
    func enableDefaults() async -> Bool {
        guard await requestAuthorizationIfNeeded() else { return false }
        for kind in [ReminderKind.morningJournal, .eveningReflection, .weeklyAssessment] {
            var updated = setting(for: kind)
            updated.isEnabled = true
            settings[kind.rawValue] = updated
        }
        persist()
        await rescheduleAll()
        return true
    }

    /// Call at launch: re-registers every enabled reminder (idempotent) and clears the pre-redesign
    /// 9 PM journal reminder, which this store now owns.
    func rescheduleAll() async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.legacyJournalReminderIdentifier])
        for kind in ReminderKind.allCases { await schedule(kind) }
        await refreshAuthorizationStatus()
    }

    func refreshAuthorizationStatus() async {
        authorizationStatus = await center.notificationSettings().authorizationStatus
    }

    // MARK: Private

    private func requestAuthorizationIfNeeded() async -> Bool {
        await refreshAuthorizationStatus()
        switch authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            await refreshAuthorizationStatus()
            return granted
        @unknown default:
            return false
        }
    }

    private func schedule(_ kind: ReminderKind) async {
        center.removePendingNotificationRequests(withIdentifiers: [kind.identifier])
        let setting = setting(for: kind)
        guard setting.isEnabled else { return }

        let content = UNMutableNotificationContent()
        content.title = kind.notificationTitle
        content.body = kind.notificationBody
        content.sound = .default
        content.userInfo = ["reminderKind": kind.rawValue]

        var time = DateComponents()
        time.hour = setting.hour
        time.minute = setting.minute
        time.weekday = kind.weekday
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: kind.identifier, content: content, trigger: trigger))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
