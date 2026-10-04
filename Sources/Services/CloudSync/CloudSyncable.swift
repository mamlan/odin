import CloudKit

// What CloudSyncService needs from a store to sync its items as individual CKRecords (the
// "growing list" shape from the sync plan — one record per item, not one blob per store). A
// store adopts this directly (in its own file, so the conformance can reach its private
// `persist()`) rather than CloudSyncService knowing anything about the store's actual model type.
@MainActor
protocol CloudSyncable: AnyObject {
    /// Builds (or rebuilds) the CKRecord for one locally-known item, for upload. Returns nil if
    /// this store doesn't recognize the ID (it belongs to a different adapter).
    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord?

    /// Merges one fetched/modified remote record into local state and persists it.
    func applyCloudRecord(_ record: CKRecord)

    /// Removes the local item matching a remote deletion.
    func applyCloudDeletion(_ recordID: CKRecord.ID)

    /// Everything this store currently holds that should exist in iCloud. Used to upload a device's
    /// existing data the first time sync runs, and again after the iCloud account changes.
    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)]
}
