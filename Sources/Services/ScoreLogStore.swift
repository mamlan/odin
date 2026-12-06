import Foundation
import CloudKit

// Which days earned a puzzle or reading boost. The puzzle and reading stores only remember the
// latest solve and which passages are finished, not when, so the score keeps its own record.
// Synced, one record per day, so the score survives a new phone.
@MainActor
final class ScoreLogStore: ObservableObject {
    struct Boosts: Codable, Equatable {
        var solvedPuzzle = false
        var readPassage = false
        /// Whether AI blocking was on the last time Odin looked that day. Nil if it never looked.
        var blockingOn: Bool?
        var blockingAt: Date?

        // A boost earned on either device counts. For blocking, the later look wins.
        func merged(with other: Boosts) -> Boosts {
            let otherIsLater = (other.blockingAt ?? .distantPast) > (blockingAt ?? .distantPast)
            let latest = otherIsLater ? other : self
            return Boosts(
                solvedPuzzle: solvedPuzzle || other.solvedPuzzle,
                readPassage: readPassage || other.readPassage,
                blockingOn: latest.blockingOn,
                blockingAt: latest.blockingAt
            )
        }
    }

    @Published private(set) var days: [String: Boosts] = [:]
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    private static let daysKey = "rethink.scoreBoosts"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.daysKey),
           let decoded = try? JSONDecoder().decode([String: Boosts].self, from: data) {
            days = decoded
        }
    }

    func recordPuzzle(day: String = UsageStore.dayKey(for: Date())) {
        record(Boosts(solvedPuzzle: true), day: day)
    }

    func recordReading(day: String = UsageStore.dayKey(for: Date())) {
        record(Boosts(readPassage: true), day: day)
    }

    /// Notes whether blocking is on right now. The latest look of the day is the one that counts,
    /// so switching it off after turning it on takes that day back. Only changes are stored.
    func recordBlocking(_ isOn: Bool, day: String = UsageStore.dayKey(for: Date()), at now: Date = Date()) {
        var boosts = days[day] ?? Boosts()
        guard boosts.blockingOn != isOn, isOn || boosts.blockingOn != nil else { return }
        boosts.blockingOn = isOn
        boosts.blockingAt = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down))
        days[day] = boosts
        persist()
        cloudSync?.markChanged(recordID: Self.recordID(day: day), recordType: Self.cloudRecordType)
    }

    private func record(_ boost: Boosts, day: String) {
        let updated = (days[day] ?? Boosts()).merged(with: boost)
        guard updated != days[day] else { return }
        days[day] = updated
        persist()
        cloudSync?.markChanged(recordID: Self.recordID(day: day), recordType: Self.cloudRecordType)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(days) else { return }
        defaults.set(data, forKey: Self.daysKey)
    }
}

extension ScoreLogStore: CloudSyncable {
    static let cloudRecordType: CKRecord.RecordType = "ScoreDay"
    private static let recordPrefix = "ScoreDay-"

    static func recordID(day: String) -> CKRecord.ID {
        CKRecord.ID(recordName: recordPrefix + day, zoneID: CloudSyncService.zoneID)
    }

    private static func day(of recordID: CKRecord.ID) -> String? {
        guard recordID.recordName.hasPrefix(recordPrefix) else { return nil }
        return String(recordID.recordName.dropFirst(recordPrefix.count))
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard let day = Self.day(of: recordID), let boosts = days[day] else { return nil }
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["solvedPuzzle"] = boosts.solvedPuzzle ? 1 : 0
        record["readPassage"] = boosts.readPassage ? 1 : 0
        if let blockingOn = boosts.blockingOn, let blockingAt = boosts.blockingAt {
            record["blockingOn"] = blockingOn ? 1 : 0
            record["blockingAt"] = blockingAt
        }
        return record
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard let day = Self.day(of: record.recordID) else { return }
        let puzzle: Int? = record["solvedPuzzle"]
        let reading: Int? = record["readPassage"]
        let blocking: Int? = record["blockingOn"]
        let blockingAt: Date? = record["blockingAt"]
        let remote = Boosts(
            solvedPuzzle: puzzle == 1,
            readPassage: reading == 1,
            blockingOn: blocking.map { $0 == 1 },
            blockingAt: blockingAt
        )
        let merged = (days[day] ?? Boosts()).merged(with: remote)
        days[day] = merged
        persist()
        if merged != remote { cloudSync?.markChanged(recordID: record.recordID, recordType: Self.cloudRecordType) }
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        guard let day = Self.day(of: recordID) else { return }
        days[day] = nil
        persist()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        days.keys.map { (Self.recordID(day: $0), Self.cloudRecordType) }
    }
}
