import CloudKit
import Foundation

// CloudKit only accepts an update to an existing record if it carries the server's current change
// tag (part of the record's "system fields"). We rebuild every outgoing record from the app's own
// data, so without this cache each update would look like a brand-new record and be rejected with
// serverRecordChanged. The cache remembers the system fields from the last time the server told us
// about each record (after a save, a fetch, or a conflict) and CloudSyncService replays them.
//
// Keyed by record name: names are UUIDs, day strings, challenge ids or fixed names, so they don't
// collide across record types. Lives in Application Support (not UserDefaults) since it grows with
// the amount of synced data. Losing it is safe — updates just conflict once and self-heal.
struct SystemFieldsCache {
    private var entries: [String: Data] = [:]
    private var isDirty = false

    private static var fileURL: URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
        let directory = base.appendingPathComponent("RethinkCloudSync", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("system-fields.plist")
    }

    static func load() -> SystemFieldsCache {
        var cache = SystemFieldsCache()
        if let url = fileURL,
           let data = try? Data(contentsOf: url),
           let decoded = try? PropertyListDecoder().decode([String: Data].self, from: data) {
            cache.entries = decoded
        }
        return cache
    }

    /// Writes the cache to disk if anything changed since the last write.
    mutating func saveIfNeeded() {
        guard isDirty, let url = Self.fileURL, let data = try? PropertyListEncoder().encode(entries) else { return }
        try? data.write(to: url, options: .atomic)
        isDirty = false
    }

    mutating func store(_ record: CKRecord) {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        entries[record.recordID.recordName] = coder.encodedData
        isDirty = true
    }

    mutating func remove(_ id: CKRecord.ID) {
        if entries.removeValue(forKey: id.recordName) != nil { isDirty = true }
    }

    mutating func removeAll() {
        entries = [:]
        isDirty = true
    }

    /// A record carrying the last-known server system fields (and no app data), or nil if the
    /// server has never told us about this record.
    func baseRecord(for id: CKRecord.ID) -> CKRecord? {
        guard let data = entries[id.recordName],
              let coder = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }
}
