import Foundation
import CloudKit

@MainActor
final class ChallengeStore: ObservableObject {
    @Published private(set) var accepted: [AcceptedChallenge] = []
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let acceptedKey = "rethink.acceptedChallenges"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar

        if let data = defaults.data(forKey: Self.acceptedKey),
           let decoded = try? JSONDecoder().decode([AcceptedChallenge].self, from: data) {
            accepted = decoded
        }
    }

    func isAccepted(_ definition: ChallengeDefinition) -> Bool {
        accepted.contains { $0.definitionId == definition.id }
    }

    func acceptedChallenge(for definition: ChallengeDefinition) -> AcceptedChallenge? {
        accepted.first { $0.definitionId == definition.id }
    }

    func start(_ definition: ChallengeDefinition, usageStore: UsageStore) {
        guard !isAccepted(definition) else { return }
        let challenge = AcceptedChallenge(definitionId: definition.id, startedAt: Date(), baselineMessageCount: usageStore.usage.count)
        accepted.append(challenge)
        persistAccepted()
        cloudSync?.markChanged(recordID: challenge.cloudRecordID, recordType: AcceptedChallenge.cloudRecordType)
    }

    func abandon(_ definition: ChallengeDefinition) {
        accepted.removeAll { $0.definitionId == definition.id }
        persistAccepted()
        cloudSync?.markDeleted(recordID: AcceptedChallenge.cloudRecordID(definitionId: definition.id), recordType: AcceptedChallenge.cloudRecordType)
    }

    func progress(for definition: ChallengeDefinition, usageStore: UsageStore, activityStore: ActivityStore) -> ChallengeProgress {
        guard let challenge = acceptedChallenge(for: definition) else {
            return ChallengeProgress(fraction: 0, isComplete: false, failed: false)
        }
        if challenge.completedAt != nil {
            return ChallengeProgress(fraction: 1, isComplete: true, failed: false)
        }

        switch definition.kind {
        case .noAIUntilNoon:
            return noAIUntilNoonProgress(challenge, usageStore: usageStore)
        case .aiDetoxHours(let hours):
            return detoxProgress(challenge, hours: hours, usageStore: usageStore)
        case .weekendClean:
            return weekendProgress(usageStore: usageStore)
        case .manualSolves(let count):
            let done = activityStore.manualWorkCount(since: challenge.startedAt)
            return ChallengeProgress(fraction: min(1, Double(done) / Double(count)), isComplete: done >= count, failed: false)
        case .writeWithoutAI:
            let done = activityStore.manualWorkCount(since: challenge.startedAt, category: .writing)
            return ChallengeProgress(fraction: done >= 1 ? 1 : 0, isComplete: done >= 1, failed: false)
        }
    }

    /// Marks any accepted challenge complete once its progress reaches 1 and awards XP (via
    /// XPStore, the single shared currency) exactly once. Call from FocusView/HomeView's
    /// onAppear — nothing pushes updates here proactively since evaluation is cheap and
    /// view-driven, same pattern as UsageStore.refreshForNewDayIfNeeded().
    func checkForCompletions(usageStore: UsageStore, activityStore: ActivityStore, xpStore: XPStore) {
        for definition in ChallengeCatalog.all {
            guard var challenge = acceptedChallenge(for: definition), challenge.completedAt == nil else { continue }
            let result = progress(for: definition, usageStore: usageStore, activityStore: activityStore)
            guard result.isComplete else { continue }
            challenge.completedAt = Date()
            challenge.xpAwarded = definition.xpReward
            xpStore.award(definition.xpReward, reason: definition.title)
            if let index = accepted.firstIndex(where: { $0.definitionId == definition.id }) {
                accepted[index] = challenge
            }
            cloudSync?.markChanged(recordID: challenge.cloudRecordID, recordType: AcceptedChallenge.cloudRecordType)
        }
        persistAccepted()
    }

    private func noAIUntilNoonProgress(_ challenge: AcceptedChallenge, usageStore: UsageStore) -> ChallengeProgress {
        let startDay = UsageStore.dayKey(for: challenge.startedAt, calendar: calendar)
        guard usageStore.usage.day == startDay else {
            // Midnight passed since accepting — same-day challenge, no longer evaluable.
            return ChallengeProgress(fraction: 0, isComplete: false, failed: true)
        }
        let stillClean = usageStore.usage.count <= challenge.baselineMessageCount
        guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) else {
            return ChallengeProgress(fraction: 0, isComplete: false, failed: false)
        }
        if Date() >= noon {
            return ChallengeProgress(fraction: stillClean ? 1 : 0, isComplete: stillClean, failed: !stillClean)
        }
        let startOfDay = calendar.startOfDay(for: Date())
        let elapsed = Date().timeIntervalSince(startOfDay)
        let total = noon.timeIntervalSince(startOfDay)
        return ChallengeProgress(fraction: stillClean ? min(0.95, elapsed / total) : 0, isComplete: false, failed: !stillClean)
    }

    private func detoxProgress(_ challenge: AcceptedChallenge, hours: Int, usageStore: UsageStore) -> ChallengeProgress {
        let windowEnd = challenge.startedAt.addingTimeInterval(TimeInterval(hours) * 3600)
        let sentSinceStart = messagesSent(since: challenge.startedAt, baseline: challenge.baselineMessageCount, usageStore: usageStore)
        let stillClean = sentSinceStart <= 0
        if Date() >= windowEnd {
            return ChallengeProgress(fraction: stillClean ? 1 : 0, isComplete: stillClean, failed: !stillClean)
        }
        let elapsed = Date().timeIntervalSince(challenge.startedAt)
        let total = windowEnd.timeIntervalSince(challenge.startedAt)
        return ChallengeProgress(fraction: stillClean ? min(0.95, elapsed / total) : 0, isComplete: false, failed: !stillClean)
    }

    // Approximates "messages sent since `date`" from daily aggregates (UsageStore has no
    // per-message timestamps yet) — exact for same-day windows, a slight overcount across a
    // day boundary since a partial start-day is counted from its full-day total.
    private func messagesSent(since date: Date, baseline: Int, usageStore: UsageStore) -> Int {
        let startDay = UsageStore.dayKey(for: date, calendar: calendar)
        if usageStore.usage.day == startDay {
            return usageStore.usage.count - baseline
        }
        var total = (usageStore.history[startDay]?.count ?? baseline) - baseline
        var cursor = date
        while true {
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            let key = UsageStore.dayKey(for: next, calendar: calendar)
            if key == usageStore.usage.day {
                total += usageStore.usage.count
                break
            }
            total += usageStore.history[key]?.count ?? 0
            cursor = next
        }
        return max(0, total)
    }

    private func weekendProgress(usageStore: UsageStore) -> ChallengeProgress {
        let today = Date()
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceSaturday = weekday % 7
        guard let saturday = calendar.date(byAdding: .day, value: -daysSinceSaturday, to: calendar.startOfDay(for: today)),
              let sunday = calendar.date(byAdding: .day, value: 1, to: saturday) else {
            return ChallengeProgress(fraction: 0, isComplete: false, failed: false)
        }

        let satStatus = usageStore.status(forDay: UsageStore.dayKey(for: saturday, calendar: calendar))
        let sunStatus = usageStore.status(forDay: UsageStore.dayKey(for: sunday, calendar: calendar))
        let satClean = satStatus == .underLimit
        let sunClean = sunStatus == .underLimit
        let satFailed = satStatus == .overLimit || satStatus == .overWithOverride
        let sunFailed = sunStatus == .overLimit || sunStatus == .overWithOverride

        if satClean && sunClean {
            return ChallengeProgress(fraction: 1, isComplete: true, failed: false)
        }
        if satFailed || sunFailed {
            return ChallengeProgress(fraction: satClean ? 0.5 : 0, isComplete: false, failed: true)
        }
        return ChallengeProgress(fraction: satClean ? 0.5 : 0, isComplete: false, failed: false)
    }

    private func persistAccepted() {
        guard let data = try? JSONEncoder().encode(accepted) else { return }
        defaults.set(data, forKey: Self.acceptedKey)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — recordName = definitionId itself,
// since a definition can only be accepted once at a time (same natural key as `id` on the model).

extension AcceptedChallenge {
    static let cloudRecordType: CKRecord.RecordType = "AcceptedChallenge"

    static func cloudRecordID(definitionId: String) -> CKRecord.ID {
        CKRecord.ID(recordName: definitionId, zoneID: CloudSyncService.zoneID)
    }

    var cloudRecordID: CKRecord.ID { Self.cloudRecordID(definitionId: definitionId) }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["definitionId"] = definitionId
        record["startedAt"] = startedAt
        record["baselineMessageCount"] = baselineMessageCount
        if let completedAt { record["completedAt"] = completedAt }
        if let xpAwarded { record["xpAwarded"] = xpAwarded }
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let definitionId: String? = record["definitionId"]
        let startedAt: Date? = record["startedAt"]
        let baselineMessageCount: Int? = record["baselineMessageCount"]
        let completedAt: Date? = record["completedAt"]
        let xpAwarded: Int? = record["xpAwarded"]
        guard let definitionId, let startedAt, let baselineMessageCount else { return nil }
        self.init(definitionId: definitionId, startedAt: startedAt, baselineMessageCount: baselineMessageCount, completedAt: completedAt, xpAwarded: xpAwarded)
    }
}

extension ChallengeStore: CloudSyncable {
    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        accepted.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard let incoming = AcceptedChallenge(cloudRecord: record) else { return }
        if let index = accepted.firstIndex(where: { $0.definitionId == incoming.definitionId }) {
            accepted[index] = incoming
        } else {
            accepted.append(incoming)
        }
        persistAccepted()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        accepted.removeAll { $0.cloudRecordID == recordID }
        persistAccepted()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        accepted.map { ($0.cloudRecordID, AcceptedChallenge.cloudRecordType) }
    }
}
