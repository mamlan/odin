import CloudKit
import Foundation

// Thin wrapper around CKSyncEngine (iOS 17+) — see the approved plan for why this over Core
// Data/SwiftData or hand-rolled CKRecord plumbing: CKSyncEngine owns the pending-change queue,
// batching, retry/backoff, incremental fetch via server change tokens, and conflict surfacing, so
// each store only has to answer "what's the CKRecord for this ID" and "apply this incoming
// record" (see CloudSyncable) rather than reimplement sync itself.
//
// Everything syncs into one custom record zone (not the default zone) — the documented CKSyncEngine
// pattern, since fetchChanges incrementally scopes by zone. Uses the app's default container, i.e.
// whatever's first in the app's `com.apple.developer.icloud-container-identifiers` entitlement —
// see project.yml. Requires that container to actually exist in the developer account (an
// account-side step only the user can do, same category as the Family Controls approval earlier).
//
// Pilot scope (per the approved plan): only JournalStore registers today. Other stores join the
// same pattern in later phases.
@MainActor
final class CloudSyncService: NSObject, ObservableObject {
    nonisolated static let zoneID = CKRecordZone.ID(zoneName: "RethinkZone", ownerName: CKCurrentUserDefaultName)

    @Published private(set) var lastSyncError: String?

    private var syncEngine: CKSyncEngine?
    private let container: CKContainer
    private var adapters: [CKRecord.RecordType: any CloudSyncable] = [:]
    // Maps a staged record's ID back to its owning adapter's record type, so the sync engine's
    // "give me the record for this ID" callback doesn't have to guess which adapter owns it.
    // Falls back to trying every adapter if the app relaunched with changes already pending from
    // a previous session (this cache itself isn't persisted — CKSyncEngine's own state is).
    private var recordTypesByID: [CKRecord.ID: CKRecord.RecordType] = [:]

    private let defaults: UserDefaults
    private static let stateKey = "rethink.cloudSync.stateSerialization"

    init(defaults: UserDefaults = .standard) {
        self.container = CKContainer.default()
        self.defaults = defaults
        super.init()
    }

    /// Call once per store, before `start()`.
    func register(_ adapter: any CloudSyncable, recordType: CKRecord.RecordType) {
        adapters[recordType] = adapter
    }

    /// Call once at app launch, after every store that wants to sync has registered.
    func start() {
        guard syncEngine == nil else { return }

        let stateData = defaults.data(forKey: Self.stateKey)
        let stateSerialization = stateData.flatMap { try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) }
        let isFirstRun = stateSerialization == nil

        let configuration = CKSyncEngine.Configuration(
            database: container.privateCloudDatabase,
            stateSerialization: stateSerialization,
            delegate: self
        )
        let engine = CKSyncEngine(configuration)
        syncEngine = engine

        if isFirstRun {
            engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
        }
    }

    /// Call after a store creates or updates a locally-tracked item, in addition to its existing
    /// local persistence — this only stages the change; CKSyncEngine decides when to actually
    /// send it.
    func markChanged(recordID: CKRecord.ID, recordType: CKRecord.RecordType) {
        recordTypesByID[recordID] = recordType
        syncEngine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
    }

    func markDeleted(recordID: CKRecord.ID, recordType: CKRecord.RecordType) {
        recordTypesByID[recordID] = recordType
        syncEngine?.state.add(pendingRecordZoneChanges: [.deleteRecord(recordID)])
    }

    private func persistState(_ serialization: CKSyncEngine.State.Serialization) {
        guard let data = try? JSONEncoder().encode(serialization) else { return }
        defaults.set(data, forKey: Self.stateKey)
    }

    private func recordForProvider(_ recordID: CKRecord.ID) -> CKRecord? {
        if let recordType = recordTypesByID[recordID], let record = adapters[recordType]?.cloudRecord(for: recordID) {
            return record
        }
        // Cold-start fallback — the engine can have pending changes from a previous launch that
        // this session's recordTypesByID cache never saw staged.
        for adapter in adapters.values {
            if let record = adapter.cloudRecord(for: recordID) {
                return record
            }
        }
        return nil
    }
}

extension CloudSyncService: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let stateUpdate):
            persistState(stateUpdate.stateSerialization)

        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications {
                let record = modification.record
                adapters[record.recordType]?.applyCloudRecord(record)
            }
            for deletion in changes.deletions {
                adapters[deletion.recordType]?.applyCloudDeletion(deletion.recordID)
            }

        case .sentRecordZoneChanges(let sent):
            for failed in sent.failedRecordSaves {
                // CKError.serverRecordChanged: last-write-wins by modification date, per the
                // approved plan — re-stage our local copy of whichever record actually won so the
                // engine doesn't keep retrying a save CloudKit already rejected.
                guard failed.error.code == .serverRecordChanged,
                      let serverRecord = failed.error.serverRecord else { continue }
                let localDate = failed.record.modificationDate ?? .distantPast
                let serverDate = serverRecord.modificationDate ?? .distantPast
                if localDate > serverDate {
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                } else {
                    adapters[serverRecord.recordType]?.applyCloudRecord(serverRecord)
                }
            }
            if !sent.failedRecordSaves.isEmpty {
                lastSyncError = "Some changes couldn't sync — will retry."
            }

        default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let changes = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        guard !changes.isEmpty else { return nil }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: changes) { [weak self] recordID in
            await self?.recordForProvider(recordID)
        }
    }
}
