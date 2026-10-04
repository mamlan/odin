import CloudKit
import Foundation

// Thin wrapper around CKSyncEngine (iOS 17+). The engine owns the pending-change queue, batching,
// incremental fetch, and automatic retry of transient errors (no network, signed out, rate limits);
// each store only answers "what's the CKRecord for this ID" and "apply this incoming record" (see
// CloudSyncable). This class adds what the engine deliberately leaves to the app:
//
//  - Account changes. Sign-in, sign-out and switching accounts all restart the engine from a clean
//    state and queue everything on this device, so local data is never lost and never needs the
//    old account's change tokens. (Local data is kept on sign-out — Rethink is local-first.)
//  - Conflicts. Updates carry the server's change tag (SystemFieldsCache); a real conflict applies
//    the server's version through the store's merge rules (SyncMerge) and re-uploads the result.
//  - First upload. A device's existing data is queued when sync first starts, in capped batches.
//  - A calm, truthful status for the UI — nothing here ever interrupts the user with an alert.
//
// Everything syncs into one custom zone of the user's private database, using the app's default
// container (first entry in the iCloud container entitlement — see project.yml).
@MainActor
final class CloudSyncService: NSObject, ObservableObject {
    nonisolated static let zoneID = CKRecordZone.ID(zoneName: "RethinkZone", ownerName: CKCurrentUserDefaultName)

    enum Status: Equatable {
        case starting
        case syncing
        case upToDate
        /// No usable connection, or iCloud briefly unavailable. The engine retries on its own.
        case offline
        case noAccount
        case restricted
        case quotaExceeded
        /// Something unexpected; the number is the CKError code, for support.
        case failed(code: Int)

        var needsAttention: Bool {
            switch self {
            case .noAccount, .restricted, .quotaExceeded, .failed: return true
            case .starting, .syncing, .upToDate, .offline: return false
            }
        }
    }

    @Published private(set) var status: Status = .starting
    @Published private(set) var lastSyncedAt: Date?

    private var syncEngine: CKSyncEngine?
    private let container: CKContainer
    private var adapters: [CKRecord.RecordType: any CloudSyncable] = [:]
    // Maps a staged record's ID back to its owning adapter's record type, so the sync engine's
    // "give me the record for this ID" callback doesn't have to guess which adapter owns it.
    // Falls back to trying every adapter after a relaunch (this cache isn't persisted).
    private var recordTypesByID: [CKRecord.ID: CKRecord.RecordType] = [:]
    private var systemFields = SystemFieldsCache()

    // Inputs to `status`, kept separate so a recovered fetch doesn't hide a failing send or vice versa.
    private var accountProblem: Status?
    private var fetchProblem: Status?
    private var sendProblem: Status?
    private var activeCycles = 0
    private var manualSyncInFlight = false
    private var reportedFailureCodes: Set<Int> = []
    private var accountObserver: Task<Void, Never>?

    private let defaults: UserDefaults
    private static let stateKey = "rethink.cloudSync.stateSerialization"
    private static let lastSyncedKey = "rethink.cloudSync.lastSyncedAt"
    private static let lastUserKey = "rethink.cloudSync.lastUserRecordName"
    // CloudKit rejects requests with too many items; the engine asks for batches until we return nil.
    private static let maxBatchSize = 150

    init(defaults: UserDefaults = .standard) {
        self.container = CKContainer.default()
        self.defaults = defaults
        super.init()
    }

    /// Call once per record type a store handles, before `start()`.
    func register(_ adapter: any CloudSyncable, recordType: CKRecord.RecordType) {
        adapters[recordType] = adapter
    }

    /// Call once at app launch, after every store has registered.
    func start() {
        guard syncEngine == nil else { return }
        systemFields = SystemFieldsCache.load()
        lastSyncedAt = defaults.object(forKey: Self.lastSyncedKey) as? Date
        buildEngine(restoringState: true)
        observeAccount()
        Task { await refreshAccountStatus() }
    }

    // MARK: Staging local changes

    /// Stage a created or updated item. CKSyncEngine decides when to actually send it, and keeps it
    /// queued (persistently) across being offline or signed out.
    func markChanged(recordID: CKRecord.ID, recordType: CKRecord.RecordType) {
        recordTypesByID[recordID] = recordType
        syncEngine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
    }

    func markDeleted(recordID: CKRecord.ID, recordType: CKRecord.RecordType) {
        recordTypesByID[recordID] = recordType
        syncEngine?.state.add(pendingRecordZoneChanges: [.deleteRecord(recordID)])
    }

    /// Queues every record this device holds. Idempotent: record IDs are deterministic, so
    /// re-sending something already in iCloud is just an update.
    func queueEverything() {
        var seen = Set<ObjectIdentifier>()
        var changes: [CKSyncEngine.PendingRecordZoneChange] = []
        for adapter in adapters.values where seen.insert(ObjectIdentifier(adapter)).inserted {
            for item in adapter.allCloudRecordIdentifiers() {
                recordTypesByID[item.id] = item.type
                changes.append(.saveRecord(item.id))
            }
        }
        syncEngine?.state.add(pendingRecordZoneChanges: changes)
    }

    // MARK: Manual sync

    /// "Sync now": fetch, then send. Errors land in `status` rather than being thrown at the UI.
    func syncNow() async {
        guard let engine = syncEngine, !manualSyncInFlight else { return }
        await refreshAccountStatus()
        // Offline/"couldn't determine" still gets an attempt; only a missing account can't sync.
        guard accountProblem != .noAccount, accountProblem != .restricted else { return }

        // Anything a previous failure (e.g. a full iCloud) caused to be dropped gets another chance.
        if sendProblem != nil || fetchProblem != nil { queueEverything() }

        manualSyncInFlight = true
        recomputeStatus()
        do { try await engine.fetchChanges() } catch { noteManualFailure(error, isFetch: true) }
        do { try await engine.sendChanges() } catch { noteManualFailure(error, isFetch: false) }
        manualSyncInFlight = false
        recomputeStatus()
    }

    private func noteManualFailure(_ error: Error, isFetch: Bool) {
        guard let ckError = error as? CKError, let problem = Self.problem(for: ckError.code) else { return }
        if isFetch { fetchProblem = problem } else { sendProblem = problem }
    }

    // MARK: Engine lifecycle

    private func buildEngine(restoringState: Bool) {
        let stateData = restoringState ? defaults.data(forKey: Self.stateKey) : nil
        let stateSerialization = stateData.flatMap { try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) }

        let configuration = CKSyncEngine.Configuration(
            database: container.privateCloudDatabase,
            stateSerialization: stateSerialization,
            delegate: self
        )
        let engine = CKSyncEngine(configuration)
        syncEngine = engine

        if stateSerialization == nil {
            // First run on this device or account: create our zone and upload what's already here.
            engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
            queueEverything()
        }
    }

    /// Throws away everything tied to the previous account/zone (change tokens, pending queue, change
    /// tags) and starts over, uploading this device's data. Deferred out of the engine's own event
    /// callback so the engine isn't torn down from inside its own delegate call.
    private func restartEngine() async {
        let old = syncEngine
        syncEngine = nil   // events from the old engine are ignored from here on
        await old?.cancelOperations()
        defaults.removeObject(forKey: Self.stateKey)
        systemFields.removeAll()
        systemFields.saveIfNeeded()
        recordTypesByID = [:]
        fetchProblem = nil
        sendProblem = nil
        activeCycles = 0
        buildEngine(restoringState: false)
        await refreshAccountStatus()
    }

    // MARK: Account

    private func observeAccount() {
        accountObserver = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged) {
                await self?.refreshAccountStatus()
            }
        }
    }

    // The engine's change tokens and pending queue belong to one iCloud user. Restart only when the
    // user genuinely differs from the last one this install saw — a new engine reports its own first
    // sign-in at startup, so restarting on every sign-in event would loop forever.
    //  - Sign-out: do nothing. Local data stays (Rethink is local-first); the engine goes dormant,
    //    keeps the queued changes, and resumes if the same account returns.
    //  - Sign-in as a different user, or switching accounts: start clean and queue this device's
    //    data for the new account.
    private func handleAccountChange(_ change: CKSyncEngine.Event.AccountChange.ChangeType) {
        let known = defaults.string(forKey: Self.lastUserKey)
        switch change {
        case .signIn(let user):
            defaults.set(user.recordName, forKey: Self.lastUserKey)
            if let known, known != user.recordName { Task { await restartEngine() } }
        case .switchAccounts(_, let user):
            defaults.set(user.recordName, forKey: Self.lastUserKey)
            if known != user.recordName { Task { await restartEngine() } }
        case .signOut:
            break
        @unknown default:
            break
        }
        Task { await refreshAccountStatus() }
    }

    private func refreshAccountStatus() async {
        do {
            switch try await container.accountStatus() {
            case .available: accountProblem = nil
            case .noAccount: accountProblem = .noAccount
            case .restricted: accountProblem = .restricted
            case .couldNotDetermine, .temporarilyUnavailable: accountProblem = .offline
            @unknown default: accountProblem = nil
            }
        } catch {
            accountProblem = .offline
        }
        recomputeStatus()
    }

    // MARK: Status

    private func recomputeStatus() {
        let next: Status
        if let problem = accountProblem ?? fetchProblem ?? sendProblem {
            next = problem
        } else if activeCycles > 0 || manualSyncInFlight {
            next = .syncing
        } else if lastSyncedAt == nil {
            next = .starting
        } else {
            next = .upToDate
        }
        if status != next { status = next }
    }

    private func markSynced() {
        let now = Date()
        lastSyncedAt = now
        defaults.set(now, forKey: Self.lastSyncedKey)
    }

    /// Maps a CloudKit error to something the UI can say. nil means "handled elsewhere" (conflicts,
    /// missing zone) and shouldn't be shown to the person at all.
    private static func problem(for code: CKError.Code) -> Status? {
        switch code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited,
             .zoneBusy, .accountTemporarilyUnavailable, .operationCancelled:
            return .offline
        case .notAuthenticated:
            return .noAccount
        case .quotaExceeded:
            return .quotaExceeded
        case .managedAccountRestricted:
            return .restricted
        case .serverRecordChanged, .zoneNotFound, .unknownItem, .batchRequestFailed, .changeTokenExpired:
            return nil
        default:
            return .failed(code: code.rawValue)
        }
    }

    private func note(_ problem: Status?, forSend: Bool) {
        guard let problem else { return }
        if forSend { sendProblem = problem } else { fetchProblem = problem }
        // Only genuinely unexpected failures are worth a report; being offline or out of iCloud
        // space is the user's situation, not a bug.
        if case .failed(let raw) = problem, reportedFailureCodes.insert(raw).inserted {
            Analytics.track(.syncFailed, ["code": raw])
        }
    }

    // MARK: Persistence helpers

    private func persistState(_ serialization: CKSyncEngine.State.Serialization) {
        guard let data = try? JSONEncoder().encode(serialization) else { return }
        defaults.set(data, forKey: Self.stateKey)
    }

    // Builds the outgoing record, carrying the server's last-known change tag when we have one so the
    // save is an update rather than a conflicting "new" record.
    private func recordForProvider(_ recordID: CKRecord.ID) -> CKRecord? {
        var built: CKRecord?
        if let recordType = recordTypesByID[recordID] {
            built = adapters[recordType]?.cloudRecord(for: recordID)
        }
        if built == nil {
            // Cold-start fallback — pending changes can outlive the in-memory type cache.
            for adapter in adapters.values {
                if let record = adapter.cloudRecord(for: recordID) {
                    built = record
                    break
                }
            }
        }
        guard let built else { return nil }
        guard let base = systemFields.baseRecord(for: recordID), base.recordType == built.recordType else { return built }

        for key in base.allKeys() where built[key] == nil { base[key] = nil }
        for key in built.allKeys() {
            let value: CKRecordValue? = built[key]
            base[key] = value
        }
        return base
    }
}

extension CloudSyncService: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine engine: CKSyncEngine) async {
        // Ignore stragglers from an engine we've already replaced (account change, zone reset).
        guard engine === syncEngine else { return }
        defer {
            systemFields.saveIfNeeded()
            recomputeStatus()
        }

        switch event {
        case .stateUpdate(let update):
            persistState(update.stateSerialization)

        case .accountChange(let change):
            handleAccountChange(change.changeType)

        case .fetchedDatabaseChanges(let changes):
            if changes.deletions.contains(where: { $0.zoneID == Self.zoneID }) {
                // Our zone was removed on the server (iCloud storage cleared, or an encrypted-data
                // reset). This device's copy is the source of truth in a local-first app, so
                // recreate the zone and upload it again rather than wiping local data.
                Task { await restartEngine() }
            }

        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications {
                let record = modification.record
                systemFields.store(record)
                adapters[record.recordType]?.applyCloudRecord(record)
            }
            for deletion in changes.deletions {
                systemFields.remove(deletion.recordID)
                adapters[deletion.recordType]?.applyCloudDeletion(deletion.recordID)
            }

        case .sentRecordZoneChanges(let sent):
            for saved in sent.savedRecords { systemFields.store(saved) }
            for id in sent.deletedRecordIDs { systemFields.remove(id) }

            for failed in sent.failedRecordSaves {
                let id = failed.record.recordID
                switch failed.error.code {
                case .serverRecordChanged:
                    // A real conflict: the server has a version we hadn't seen. Remember its change
                    // tag, fold its data into ours through the store's merge rules, then send the
                    // merged result on top of it.
                    guard let serverRecord = failed.error.serverRecord else { continue }
                    systemFields.store(serverRecord)
                    adapters[serverRecord.recordType]?.applyCloudRecord(serverRecord)
                    engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                case .zoneNotFound:
                    engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
                    engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                case .unknownItem:
                    // The server no longer has it (but we do): create it again.
                    systemFields.remove(id)
                    engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                case .batchRequestFailed:
                    // Collateral damage from another record in the same request failing.
                    engine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                default:
                    note(Self.problem(for: failed.error.code), forSend: true)
                }
            }
            for (_, error) in sent.failedRecordDeletes where error.code != .unknownItem {
                note(Self.problem(for: error.code), forSend: true)
            }

        case .sentDatabaseChanges(let sent):
            for failure in sent.failedZoneSaves {
                note(Self.problem(for: failure.error.code), forSend: true)
            }

        case .willFetchChanges:
            activeCycles += 1
            fetchProblem = nil

        case .didFetchRecordZoneChanges(let result):
            if let error = result.error {
                switch error.code {
                case .zoneNotFound:
                    // Brand-new account: the zone doesn't exist until our pending zone save lands.
                    engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
                case .changeTokenExpired:
                    Task { await restartEngine() }
                default:
                    note(Self.problem(for: error.code), forSend: false)
                }
            }

        case .didFetchChanges:
            activeCycles = max(0, activeCycles - 1)
            if fetchProblem == nil { markSynced() }

        case .willSendChanges:
            activeCycles += 1
            sendProblem = nil

        case .didSendChanges:
            activeCycles = max(0, activeCycles - 1)
            if sendProblem == nil { markSynced() }

        case .willFetchRecordZoneChanges:
            break

        @unknown default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        guard !pending.isEmpty else { return nil }
        let batch = Array(pending.prefix(Self.maxBatchSize))
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: batch) { [weak self] recordID in
            await self?.recordForProvider(recordID)
        }
    }
}
