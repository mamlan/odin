import Foundation
import CloudKit

// Main-app-only config, unlike BlockingState — the Monitor extension doesn't need to know *which*
// days/hours were chosen, only that a given DeviceActivityName belongs to the schedule family
// (see AppBlockingConstants.isScheduleActivity). The OS already bakes the actual times into each
// DeviceActivitySchedule at registration; this just backs the editor UI and survives relaunches.
@MainActor
final class FocusScheduleStore: ObservableObject {
    @Published var schedule: FocusSchedule {
        didSet {
            persist()
            if !isApplyingRemoteChange {
                scheduleUpdatedAt = Date()
                defaults.set(scheduleUpdatedAt, forKey: Self.updatedAtKey)
                markCloudChanged()
            }
        }
    }
    // When the person last changed the schedule — last-writer-wins when syncing between devices.
    private var scheduleUpdatedAt: Date

    weak var cloudSync: CloudSyncService?
    // Guards against re-staging a change just applied FROM CloudKit as a new local edit.
    private var isApplyingRemoteChange = false

    private let defaults: UserDefaults
    private static let key = "rethink.focusSchedule"
    private static let updatedAtKey = "rethink.focusScheduleUpdatedAt"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        scheduleUpdatedAt = defaults.object(forKey: Self.updatedAtKey) as? Date ?? SyncMerge.neverEdited
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(FocusSchedule.self, from: data) {
            schedule = decoded
        } else {
            schedule = FocusSchedule()
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(schedule) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — one fixed-ID record, this store's
// scalar-state shape per the approved plan.

extension FocusScheduleStore: CloudSyncable {
    static let cloudRecordType: CKRecord.RecordType = "FocusScheduleState"
    private static var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "FocusScheduleState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard recordID == Self.cloudRecordID else { return nil }
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["isEnabled"] = schedule.isEnabled
        record["activeWeekdays"] = Array(schedule.activeWeekdays)
        record["startHour"] = schedule.startHour
        record["startMinute"] = schedule.startMinute
        record["endHour"] = schedule.endHour
        record["endMinute"] = schedule.endMinute
        record["updatedAt"] = scheduleUpdatedAt
        return record
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard record.recordID == Self.cloudRecordID else { return }
        let isEnabled: Bool? = record["isEnabled"]
        let activeWeekdays: [Int]? = record["activeWeekdays"]
        let startHour: Int? = record["startHour"]
        let startMinute: Int? = record["startMinute"]
        let endHour: Int? = record["endHour"]
        let endMinute: Int? = record["endMinute"]
        let remoteUpdatedAt: Date? = record["updatedAt"]
        guard let isEnabled, let activeWeekdays, let startHour, let startMinute, let endHour, let endMinute else { return }

        // Last-writer-wins: keep this device's schedule if it was edited more recently, and send it back.
        guard SyncMerge.adoptsRemote(localEditedAt: scheduleUpdatedAt, remoteEditedAt: remoteUpdatedAt ?? SyncMerge.neverEdited) else {
            markCloudChanged()
            return
        }

        scheduleUpdatedAt = remoteUpdatedAt ?? SyncMerge.neverEdited
        defaults.set(scheduleUpdatedAt, forKey: Self.updatedAtKey)
        isApplyingRemoteChange = true
        schedule = FocusSchedule(isEnabled: isEnabled, activeWeekdays: Set(activeWeekdays), startHour: startHour, startMinute: startMinute, endHour: endHour, endMinute: endMinute)
        isApplyingRemoteChange = false
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        [(Self.cloudRecordID, Self.cloudRecordType)]
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        // Single fixed-ID record — nothing to remove locally; the next local change re-creates it.
    }

    private func markCloudChanged() {
        cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType)
    }
}
