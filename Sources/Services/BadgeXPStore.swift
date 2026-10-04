import Foundation
import CloudKit

// Badges (BadgeCatalog) were the one unlock system left outside the unified XP currency — this
// pays them into it, exactly once each, the same "already paid" tracking pattern as
// DailyQuestStore.paidQuestIds and ChallengeStore's per-challenge xpAwarded.
@MainActor
final class BadgeXPStore: ObservableObject {
    @Published private(set) var paidBadgeIds: Set<String> = []
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    private static let paidIdsKey = "rethink.badgeXP.paidIds"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        paidBadgeIds = Set(defaults.stringArray(forKey: Self.paidIdsKey) ?? [])
    }

    func isPaid(_ badge: BadgeDefinition) -> Bool {
        paidBadgeIds.contains(badge.id)
    }

    /// Awards XP for any badge unlocked since it was last checked, exactly once per badge, ever
    /// (badges don't re-lock, so unlike quests this never resets). Call from ProfileView's
    /// onAppear — same view-driven, idempotent pattern as ChallengeStore/DailyQuestStore.
    func checkForCompletions(context: BadgeContext, xpStore: XPStore) {
        for badge in BadgeCatalog.all {
            guard !paidBadgeIds.contains(badge.id), badge.isUnlocked(context) else { continue }
            paidBadgeIds.insert(badge.id)
            xpStore.award(badge.xpReward, reason: badge.title)
        }
        persist()
        cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType)
    }

    private func persist() {
        defaults.set(Array(paidBadgeIds), forKey: Self.paidIdsKey)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — one fixed-ID record, this store's
// scalar-state shape per the approved plan.

extension BadgeXPStore: CloudSyncable {
    static let cloudRecordType: CKRecord.RecordType = "BadgeXPState"
    static var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "BadgeXPState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard recordID == Self.cloudRecordID else { return nil }
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["paidBadgeIds"] = Array(paidBadgeIds)
        return record
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard record.recordID == Self.cloudRecordID else { return }
        let paidBadgeIds: [String]? = record["paidBadgeIds"]
        guard let paidBadgeIds else { return }
        self.paidBadgeIds = Set(paidBadgeIds)
        persist()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        // Single fixed-ID record — nothing to remove locally; the next local change re-creates it.
    }
}
