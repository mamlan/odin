import Foundation
import CloudKit

// Owns focus-session state only — it doesn't touch ActivityStore or UsageStore itself. Callers
// (FocusView) log the completed-session activity event and any challenge-progress check after
// calling end()/refreshIfExpired(), so this store stays a plain timer/history model.
@MainActor
final class FocusSessionStore: ObservableObject {
    @Published private(set) var activeSession: FocusSession?
    @Published private(set) var history: [FocusSessionRecord] = []
    // activeSession stays local-only (transient, per the approved plan) — only `history` syncs.
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    private static let activeSessionKey = "rethink.activeFocusSession"
    private static let historyKey = "rethink.focusSessionHistory"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: Self.activeSessionKey),
           let decoded = try? JSONDecoder().decode(FocusSession.self, from: data) {
            activeSession = decoded
        }
        if let data = defaults.data(forKey: Self.historyKey),
           let decoded = try? JSONDecoder().decode([FocusSessionRecord].self, from: data) {
            history = decoded
        }
    }

    var isActive: Bool {
        guard let activeSession else { return false }
        return Date() < activeSession.endsAt
    }

    func start(reason: FocusReason, category: ActivityCategory?, durationMinutes: Int = 60, kind: FocusSessionKind = .thinkFirst) {
        activeSession = FocusSession(id: UUID(), startedAt: Date(), durationMinutes: durationMinutes, reason: reason, category: category, kind: kind)
        persistActiveSession()
    }

    /// Ends the active session, whether it ran to completion or is being stopped early, and
    /// records it to history. Returns the record so the caller can log an ActivityEvent.
    @discardableResult
    func end() -> FocusSessionRecord? {
        guard let session = activeSession else { return nil }
        let actualMinutes = min(session.durationMinutes, Int(Date().timeIntervalSince(session.startedAt) / 60))
        let record = FocusSessionRecord(
            id: session.id,
            completedAt: Date(),
            reason: session.reason,
            category: session.category,
            plannedMinutes: session.durationMinutes,
            actualMinutes: max(0, actualMinutes),
            wasFullyCompleted: Date() >= session.endsAt,
            kind: session.kind
        )
        history.append(record)
        activeSession = nil
        persistActiveSession()
        persistHistory()
        cloudSync?.markChanged(recordID: record.cloudRecordID, recordType: FocusSessionRecord.cloudRecordType)
        Analytics.track(.focusSessionEnded, [
            "kind": record.kind.rawValue,
            "planned_minutes": record.plannedMinutes,
            "actual_minutes": record.actualMinutes,
            "completed": record.wasFullyCompleted,
        ])
        return record
    }

    /// Call on app foreground — finalizes a session that ran to completion while the app wasn't
    /// open, same as UsageStore.refreshForNewDayIfNeeded() does for day rollovers.
    @discardableResult
    func refreshIfExpired() -> FocusSessionRecord? {
        guard let activeSession, Date() >= activeSession.endsAt else { return nil }
        return end()
    }

    func totalFocusMinutes(forLastDays days: Int, offsetDays: Int = 0) -> Int {
        recentRecords(forLastDays: days, offsetDays: offsetDays).reduce(0) { $0 + $1.actualMinutes }
    }

    func averageSessionMinutes(forLastDays days: Int) -> Double {
        let records = recentRecords(forLastDays: days)
        guard !records.isEmpty else { return 0 }
        return Double(records.reduce(0) { $0 + $1.actualMinutes }) / Double(records.count)
    }

    func sessionCount(forLastDays days: Int) -> Int {
        recentRecords(forLastDays: days).count
    }

    // Kind-filtered variants for the Focus hub's per-card metadata ("30 min · 4x this week" on
    // the Think First card specifically, not blended with Focus Timer sessions).
    func sessionCount(forLastDays days: Int, kind: FocusSessionKind) -> Int {
        recentRecords(forLastDays: days).filter { $0.kind == kind }.count
    }

    func averageSessionMinutes(forLastDays days: Int, kind: FocusSessionKind) -> Double {
        let records = recentRecords(forLastDays: days).filter { $0.kind == kind }
        guard !records.isEmpty else { return 0 }
        return Double(records.reduce(0) { $0 + $1.actualMinutes }) / Double(records.count)
    }

    /// Most recent completed sessions across both kinds, newest first — backs the hub's "Recent
    /// Sessions" list.
    func recentHistory(limit: Int) -> [FocusSessionRecord] {
        Array(history.sorted { $0.completedAt > $1.completedAt }.prefix(limit))
    }

    // offsetDays shifts the whole window into the past — offsetDays: 1, days: 1 means "yesterday
    // only," used by Home's Thinking Score delta (today vs. yesterday).
    private func recentRecords(forLastDays days: Int, offsetDays: Int = 0) -> [FocusSessionRecord] {
        let today = Calendar.current.startOfDay(for: Date())
        guard let windowEnd = Calendar.current.date(byAdding: .day, value: -offsetDays + 1, to: today),
              let windowStart = Calendar.current.date(byAdding: .day, value: -offsetDays - days + 1, to: today) else { return [] }
        return history.filter { $0.completedAt >= windowStart && $0.completedAt < windowEnd }
    }

    /// Replaces history with a plausible spread of completed sessions over the last 14 days —
    /// `end()` always stamps `Date()`, so backdated demo records are built directly. Dev/demo
    /// convenience data only — intentionally not staged to CloudKit (see `end()`).
    func seedDemoData() {
        var rng = SeededGenerator(seed: 55512)
        let calendar = Calendar.current
        var records: [FocusSessionRecord] = []

        for offset in 0..<14 where Int.random(in: 0...2, using: &rng) == 0 {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: Date())) else { continue }
            let hour = Int.random(in: 9...20, using: &rng)
            let completedAt = calendar.date(byAdding: .hour, value: hour, to: dayStart) ?? dayStart
            let planned = 60
            let fullyCompleted = Bool.random(using: &rng)
            let actual = fullyCompleted ? planned : Int.random(in: 20...50, using: &rng)
            records.append(FocusSessionRecord(
                id: UUID(),
                completedAt: completedAt,
                reason: FocusReason.allCases.randomElement(using: &rng) ?? .stuck,
                category: ActivityCategory.allCases.randomElement(using: &rng),
                plannedMinutes: planned,
                actualMinutes: actual,
                wasFullyCompleted: fullyCompleted,
                kind: Bool.random(using: &rng) ? .thinkFirst : .timer
            ))
        }

        history = records.sorted { $0.completedAt < $1.completedAt }
        activeSession = nil
        persistActiveSession()
        persistHistory()
    }

    private func persistActiveSession() {
        guard let activeSession else {
            defaults.removeObject(forKey: Self.activeSessionKey)
            return
        }
        guard let data = try? JSONEncoder().encode(activeSession) else { return }
        defaults.set(data, forKey: Self.activeSessionKey)
    }

    private func persistHistory() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: Self.historyKey)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/)

extension FocusSessionRecord {
    static let cloudRecordType: CKRecord.RecordType = "FocusSessionRecord"

    var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["completedAt"] = completedAt
        record["reason"] = reason.rawValue
        if let category { record["category"] = category.rawValue }
        record["plannedMinutes"] = plannedMinutes
        record["actualMinutes"] = actualMinutes
        record["wasFullyCompleted"] = wasFullyCompleted
        record["kind"] = kind.rawValue
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let completedAt: Date? = record["completedAt"]
        let reasonRaw: String? = record["reason"]
        let categoryRaw: String? = record["category"]
        let plannedMinutes: Int? = record["plannedMinutes"]
        let actualMinutes: Int? = record["actualMinutes"]
        let wasFullyCompleted: Bool? = record["wasFullyCompleted"]
        let kindRaw: String? = record["kind"]
        guard
            let completedAt, let reasonRaw, let reason = FocusReason(rawValue: reasonRaw),
            let plannedMinutes, let actualMinutes, let wasFullyCompleted,
            let kindRaw, let kind = FocusSessionKind(rawValue: kindRaw),
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        self.init(id: id, completedAt: completedAt, reason: reason, category: categoryRaw.flatMap(ActivityCategory.init(rawValue:)), plannedMinutes: plannedMinutes, actualMinutes: actualMinutes, wasFullyCompleted: wasFullyCompleted, kind: kind)
    }
}

extension FocusSessionStore: CloudSyncable {
    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        history.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard let incoming = FocusSessionRecord(cloudRecord: record) else { return }
        if let index = history.firstIndex(where: { $0.id == incoming.id }) {
            history[index] = incoming
        } else {
            history.append(incoming)
        }
        persistHistory()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        history.removeAll { $0.cloudRecordID == recordID }
        persistHistory()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        history.map { ($0.cloudRecordID, FocusSessionRecord.cloudRecordType) }
    }
}
