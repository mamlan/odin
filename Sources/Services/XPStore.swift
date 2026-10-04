import Foundation
import CloudKit

// The single currency every rewardable action in the app feeds — challenges, puzzles, manual
// work logs, journal entries, focus sessions, and daily quests all call award() here instead of
// keeping their own XP counters.
@MainActor
final class XPStore: ObservableObject {
    // lastAward stays local-only (ephemeral toast flag, per the approved plan).
    weak var cloudSync: CloudSyncService?
    // Lifetime total — drives level/title, NEVER decreases. Spending (e.g. a streak freeze)
    // must not lower your rank, so it only touches spentXP below.
    @Published private(set) var totalXP: Int
    // Current balance — increases with every award() alongside totalXP, decreases with spend().
    // Same underlying currency as totalXP, just tracked separately so "how much you've earned"
    // and "how much you have to spend" don't collapse into one number that can go backwards.
    // Total XP ever spent. The spendable balance is derived (totalXP - spentXP) rather than stored,
    // so the two stored numbers only ever grow — which is what lets two devices' XP be merged
    // without either one being able to lower the other's (see SyncMerge.xp).
    @Published private(set) var spentXP: Int
    var spendableXP: Int { max(0, totalXP - spentXP) }
    // Bounded ledger for windowed queries (xpEarned(forLastDays:)) — earn events only, spending
    // doesn't appear here since this measures effort, not current balance.
    @Published private(set) var recentAwards: [XPAward]
    // Set by award() so a view can show a brief "+N XP" toast; the view clears it after showing.
    @Published var lastAward: XPAward?

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let totalKey = "rethink.xp.total"
    private static let spentKey = "rethink.xp.spent"
    // Pre-sync builds stored the balance itself; read once to derive spentXP, then never again.
    private static let legacySpendableKey = "rethink.xp.spendable"
    private static let awardsKey = "rethink.xp.recentAwards"
    private static let retentionDays = 60

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        let storedTotal = defaults.integer(forKey: Self.totalKey)
        totalXP = storedTotal
        let storedSpent: Int
        if defaults.object(forKey: Self.spentKey) != nil {
            storedSpent = defaults.integer(forKey: Self.spentKey)
        } else if defaults.object(forKey: Self.legacySpendableKey) != nil {
            storedSpent = max(0, storedTotal - defaults.integer(forKey: Self.legacySpendableKey))
            defaults.set(storedSpent, forKey: Self.spentKey)
        } else {
            storedSpent = 0
        }
        spentXP = storedSpent

        if let data = defaults.data(forKey: Self.awardsKey),
           let decoded = try? JSONDecoder().decode([XPAward].self, from: data) {
            recentAwards = decoded
        } else {
            recentAwards = []
        }
        trimOldAwards()
    }

    var level: Int { LevelCatalog.level(for: totalXP) }
    var title: String { LevelCatalog.title(for: level) }
    var xpIntoCurrentLevel: Int { totalXP - LevelCatalog.thresholdXP(for: level) }
    var xpForNextLevel: Int { LevelCatalog.thresholdXP(for: level + 1) - LevelCatalog.thresholdXP(for: level) }

    var progressToNextLevel: Double {
        guard xpForNextLevel > 0 else { return 1 }
        return min(1, Double(xpIntoCurrentLevel) / Double(xpForNextLevel))
    }

    func award(_ amount: Int, reason: String) {
        guard amount > 0 else { return }
        totalXP += amount
        let entry = XPAward(date: Date(), amount: amount, reason: reason)
        recentAwards.append(entry)
        lastAward = entry
        trimOldAwards()
        persist()
        cloudSync?.markChanged(recordID: entry.cloudRecordID, recordType: XPAward.cloudRecordType)
        markStateChanged()
    }

    /// Spends from the current balance only — totalXP (and therefore level) is untouched.
    /// Returns false without doing anything if the balance is too low.
    @discardableResult
    func spend(_ amount: Int, reason: String) -> Bool {
        guard amount > 0, spendableXP >= amount else { return false }
        spentXP += amount
        persist()
        markStateChanged()
        return true
    }

    private func markStateChanged() {
        cloudSync?.markChanged(recordID: Self.xpStateRecordID, recordType: Self.xpStateRecordType)
    }

    func xpEarned(forLastDays days: Int) -> Int {
        guard let cutoff = calendar.date(byAdding: .day, value: -days + 1, to: calendar.startOfDay(for: Date())) else { return 0 }
        return recentAwards.filter { $0.date >= cutoff }.reduce(0) { $0 + $1.amount }
    }

    /// Replaces XP state with a plausible earn history — `award()` always stamps `Date()`, so
    /// backdated demo entries are built directly. Leaves `spendableXP` a bit below `totalXP` so
    /// the streak-freeze purchase button in Focus Schedule reads as a real, affordable choice.
    /// Dev/demo convenience data only — intentionally not staged to CloudKit.
    func seedDemoData() {
        var rng = SeededGenerator(seed: 741852)
        let reasons = ["Focus session", "Logged manual work", "Completed a daily quest", "Journal entry", "Completed a reasoning check"]
        var awards: [XPAward] = []
        var total = 0

        for offset in stride(from: 13, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let awardsToday = Int.random(in: 0...2, using: &rng)
            for _ in 0..<awardsToday {
                let amount = Int.random(in: 5...30, using: &rng)
                total += amount
                awards.append(XPAward(date: date, amount: amount, reason: reasons.randomElement(using: &rng) ?? "Focus session"))
            }
        }

        totalXP = total
        spentXP = min(80, total)
        recentAwards = awards
        lastAward = nil
        persist()
    }

    private func trimOldAwards() {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays, to: calendar.startOfDay(for: Date())) else { return }
        recentAwards.removeAll { $0.date < cutoff }
    }

    private func persist() {
        defaults.set(totalXP, forKey: Self.totalKey)
        defaults.set(spentXP, forKey: Self.spentKey)
        guard let data = try? JSONEncoder().encode(recentAwards) else { return }
        defaults.set(data, forKey: Self.awardsKey)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — two record shapes in one store:
// XPAward per earn event (list), plus one fixed-ID XPState record for totalXP/spentXP (scalar).
// The totals come from XPState alone — applying an incoming XPAward never touches them, so the two
// shapes can't double-count. XPState merges per SyncMerge.xp: both numbers only grow, so a stale
// device can never lower anyone's XP.

extension XPAward {
    static let cloudRecordType: CKRecord.RecordType = "XPAward"

    var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["date"] = date
        record["amount"] = amount
        record["reason"] = reason
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let date: Date? = record["date"]
        let amount: Int? = record["amount"]
        let reason: String? = record["reason"]
        guard
            let date, let amount, let reason,
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        self.init(id: id, date: date, amount: amount, reason: reason)
    }
}

extension XPStore: CloudSyncable {
    static let xpStateRecordType: CKRecord.RecordType = "XPState"
    private static var xpStateRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "XPState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        if recordID == Self.xpStateRecordID {
            return makeStateCloudRecord()
        }
        return recentAwards.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func applyCloudRecord(_ record: CKRecord) {
        if record.recordID == Self.xpStateRecordID {
            applyStateCloudRecord(record)
            return
        }
        guard let incoming = XPAward(cloudRecord: record) else { return }
        if let index = recentAwards.firstIndex(where: { $0.id == incoming.id }) {
            recentAwards[index] = incoming
        } else {
            recentAwards.append(incoming)
        }
        persist()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        guard recordID != Self.xpStateRecordID else { return }
        recentAwards.removeAll { $0.cloudRecordID == recordID }
        persist()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        recentAwards.map { ($0.cloudRecordID, XPAward.cloudRecordType) }
            + [(Self.xpStateRecordID, Self.xpStateRecordType)]
    }

    private func makeStateCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.xpStateRecordType, recordID: Self.xpStateRecordID)
        record["totalXP"] = totalXP
        record["spentXP"] = spentXP
        return record
    }

    private func applyStateCloudRecord(_ record: CKRecord) {
        let remoteTotal: Int? = record["totalXP"]
        let remoteSpent: Int? = record["spentXP"]
        // A record written by a pre-merge build carries the balance instead of the spent total.
        let legacySpendable: Int? = record["spendableXP"]
        guard let remoteTotal else { return }
        let spent = remoteSpent ?? max(0, remoteTotal - (legacySpendable ?? remoteTotal))

        let remote = SyncMerge.XP(totalXP: remoteTotal, spentXP: spent)
        let merged = SyncMerge.xp(local: SyncMerge.XP(totalXP: totalXP, spentXP: spentXP), remote: remote)
        totalXP = merged.totalXP
        spentXP = merged.spentXP
        defaults.set(totalXP, forKey: Self.totalKey)
        defaults.set(spentXP, forKey: Self.spentKey)
        // This device knew something the server didn't — send the merged result back.
        if merged != remote { markStateChanged() }
    }
}
