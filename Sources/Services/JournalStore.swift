import Foundation
import CloudKit

@MainActor
final class JournalStore: ObservableObject {
    @Published private(set) var entries: [JournalEntry] = []

    // Pilot store for CloudKit sync (see the approved plan) — set once at app launch via
    // CloudSyncService.register, nil (and harmless) until then or if sync is unavailable.
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    // v2: the old key held a [String: JournalEntry] dictionary (one fixed-shape entry per day);
    // this is a different shape entirely ([JournalEntry], many-per-day), so it gets a fresh key
    // rather than attempting a migration of what was pre-launch dev content.
    private static let entriesKey = "rethink.journalEntries.v2"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.entriesKey),
           let decoded = try? JSONDecoder().decode([JournalEntry].self, from: data) {
            entries = decoded
        }
    }

    @discardableResult
    func add(
        title: String,
        body: String,
        category: JournalCategory,
        day: String = UsageStore.dayKey(for: Date()),
        createdAt: Date = Date()
    ) -> JournalEntry {
        let entry = JournalEntry(id: UUID(), day: day, title: title, body: body, category: category, createdAt: createdAt)
        entries.insert(entry, at: 0)
        persist()
        cloudSync?.markChanged(recordID: entry.cloudRecordID, recordType: JournalEntry.cloudRecordType)
        return entry
    }

    func entries(forDay day: String) -> [JournalEntry] {
        entries.filter { $0.day == day }
    }

    func hasEntry(forDay day: String) -> Bool {
        !entries(forDay: day).isEmpty
    }

    var sortedEntries: [JournalEntry] {
        entries.sorted { $0.createdAt > $1.createdAt }
    }

    /// nil returns every entry (the "All" filter pill).
    func entries(in category: JournalCategory?) -> [JournalEntry] {
        guard let category else { return sortedEntries }
        return sortedEntries.filter { $0.category == category }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.entriesKey)
    }
}

// MARK: - CloudKit sync (pilot store — see Sources/Services/CloudSync/)

extension JournalEntry {
    static let cloudRecordType: CKRecord.RecordType = "JournalEntry"

    var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["day"] = day
        record["title"] = title
        record["body"] = body
        record["category"] = category.rawValue
        record["createdAt"] = createdAt
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let day: String? = record["day"]
        let title: String? = record["title"]
        let body: String? = record["body"]
        let categoryRaw: String? = record["category"]
        let createdAt: Date? = record["createdAt"]
        guard
            let day, let title, let body, let categoryRaw,
            let category = JournalCategory(rawValue: categoryRaw),
            let createdAt,
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        self.init(id: id, day: day, title: title, body: body, category: category, createdAt: createdAt)
    }
}

// In this file (not CloudSyncService) specifically so the conformance can call the private
// `persist()` above — CloudSyncService never touches JournalStore's storage format directly, it
// only ever sees CKRecords.
extension JournalStore: CloudSyncable {
    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        entries.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard let incoming = JournalEntry(cloudRecord: record) else { return }
        if let index = entries.firstIndex(where: { $0.id == incoming.id }) {
            entries[index] = incoming
        } else {
            entries.append(incoming)
        }
        persist()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        entries.removeAll { $0.cloudRecordID == recordID }
        persist()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        entries.map { ($0.cloudRecordID, JournalEntry.cloudRecordType) }
    }
}
