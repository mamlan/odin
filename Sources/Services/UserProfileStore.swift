import Foundation
import CloudKit

// Answers from onboarding (and later editable in Settings). Kept separate from UsageStore since
// it's preference data, not usage/streak state.
@MainActor
final class UserProfileStore: ObservableObject {
    weak var cloudSync: CloudSyncService?
    // Guards against re-staging a change just applied FROM CloudKit as a new local edit — the
    // didSet observers below can't otherwise tell the two apart.
    private var isApplyingRemoteChange = false

    nonisolated static let thinkingGoalOptions = [10, 20, 30, 45, 60]
    nonisolated static let defaultThinkingGoalMinutes = 20

    // Tolerant decode throughout: enum-valued sets are read as raw strings and unknown values
    // dropped (the Motivation options changed with the redesigned onboarding), and fields added
    // later fall back to defaults instead of discarding the whole saved profile.
    private struct Snapshot: Codable {
        var name: String = ""
        var motivations: Set<Motivation> = []
        var aiUsageStyles: Set<AIUsageStyle> = []
        var focusCategories: Set<ActivityCategory> = []
        var selectedSiteIds: Set<String> = []
        var dailyThinkingGoalMinutes = UserProfileStore.defaultThinkingGoalMinutes
        var updatedAt = SyncMerge.neverEdited

        enum CodingKeys: String, CodingKey {
            case name, motivations, aiUsageStyles, focusCategories, selectedSiteIds, dailyThinkingGoalMinutes, updatedAt
        }

        init(
            name: String = "",
            motivations: Set<Motivation> = [],
            aiUsageStyles: Set<AIUsageStyle> = [],
            focusCategories: Set<ActivityCategory> = [],
            selectedSiteIds: Set<String> = [],
            dailyThinkingGoalMinutes: Int = UserProfileStore.defaultThinkingGoalMinutes,
            updatedAt: Date = SyncMerge.neverEdited
        ) {
            self.name = name
            self.motivations = motivations
            self.aiUsageStyles = aiUsageStyles
            self.focusCategories = focusCategories
            self.selectedSiteIds = selectedSiteIds
            self.dailyThinkingGoalMinutes = dailyThinkingGoalMinutes
            self.updatedAt = updatedAt
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
            motivations = Set((try container.decodeIfPresent([String].self, forKey: .motivations) ?? []).compactMap(Motivation.init(rawValue:)))
            aiUsageStyles = Set((try container.decodeIfPresent([String].self, forKey: .aiUsageStyles) ?? []).compactMap(AIUsageStyle.init(rawValue:)))
            focusCategories = Set((try container.decodeIfPresent([String].self, forKey: .focusCategories) ?? []).compactMap(ActivityCategory.init(rawValue:)))
            selectedSiteIds = Set(try container.decodeIfPresent([String].self, forKey: .selectedSiteIds) ?? [])
            dailyThinkingGoalMinutes = try container.decodeIfPresent(Int.self, forKey: .dailyThinkingGoalMinutes) ?? UserProfileStore.defaultThinkingGoalMinutes
            updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? SyncMerge.neverEdited
        }
    }

    // Empty means "not set" — HomeView's greeting falls back to no name rather than showing a
    // placeholder like "there".
    @Published var name: String { didSet { localEdit() } }
    @Published var motivations: Set<Motivation> { didSet { localEdit() } }
    @Published var aiUsageStyles: Set<AIUsageStyle> { didSet { localEdit() } }
    @Published var focusCategories: Set<ActivityCategory> { didSet { localEdit() } }
    // Empty means "no preference" — pickers show every app.
    @Published var selectedSiteIds: Set<String> { didSet { localEdit() } }
    // Daily target for independent-thinking time, chosen in onboarding and editable in Account.
    @Published var dailyThinkingGoalMinutes: Int { didSet { localEdit() } }

    // When the person last changed anything here — last-writer-wins when syncing between devices.
    private var profileUpdatedAt: Date

    private let defaults: UserDefaults
    private static let key = "rethink.userProfile"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let snapshot = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
        name = snapshot.name
        motivations = snapshot.motivations
        aiUsageStyles = snapshot.aiUsageStyles
        focusCategories = snapshot.focusCategories
        selectedSiteIds = snapshot.selectedSiteIds
        dailyThinkingGoalMinutes = snapshot.dailyThinkingGoalMinutes
        profileUpdatedAt = snapshot.updatedAt
    }

    var primaryMotivation: Motivation? {
        Motivation.allCases.first { motivations.contains($0) }
    }

    /// Selected apps first (catalog order), then the rest — so a picker leads with what the
    /// person actually uses without hiding the others.
    var orderedSiteIds: [String] {
        let all = AISiteCatalog.orderedIds
        return all.filter { selectedSiteIds.contains($0) } + all.filter { !selectedSiteIds.contains($0) }
    }

    // Every property's didSet funnels here. Local edits stamp the edit time; changes applied from
    // iCloud (isApplyingRemoteChange) must not, or they'd look like fresh local edits and bounce back.
    private func localEdit() {
        if !isApplyingRemoteChange { profileUpdatedAt = Date() }
        persist()
        markChangedIfLocal()
    }

    private func markChangedIfLocal() {
        guard !isApplyingRemoteChange else { return }
        cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType)
    }

    private func persist() {
        let snapshot = Snapshot(
            name: name,
            motivations: motivations,
            aiUsageStyles: aiUsageStyles,
            focusCategories: focusCategories,
            selectedSiteIds: selectedSiteIds,
            dailyThinkingGoalMinutes: dailyThinkingGoalMinutes,
            updatedAt: profileUpdatedAt
        )
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — one fixed-ID record, this store's
// scalar-state shape per the approved plan. Set<T> fields round-trip as [String] rawValue arrays
// since Set/Dictionary aren't CKRecordValueProtocol types directly, but Array<String> is.
// aiUsageStyles/dailyThinkingGoalMinutes are optional on read so a record written before they
// existed still applies cleanly. (Reminder settings are per-device and live in ReminderStore.)

extension UserProfileStore: CloudSyncable {
    static let cloudRecordType: CKRecord.RecordType = "UserProfileState"
    private static var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "UserProfileState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard recordID == Self.cloudRecordID else { return nil }
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["name"] = name
        record["motivations"] = motivations.map(\.rawValue)
        record["aiUsageStyles"] = aiUsageStyles.map(\.rawValue)
        record["focusCategories"] = focusCategories.map(\.rawValue)
        record["selectedSiteIds"] = Array(selectedSiteIds)
        record["dailyThinkingGoalMinutes"] = dailyThinkingGoalMinutes
        record["updatedAt"] = profileUpdatedAt
        return record
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard record.recordID == Self.cloudRecordID else { return }
        let name: String? = record["name"]
        let motivationsRaw: [String]? = record["motivations"]
        let aiUsageStylesRaw: [String]? = record["aiUsageStyles"]
        let focusCategoriesRaw: [String]? = record["focusCategories"]
        let selectedSiteIds: [String]? = record["selectedSiteIds"]
        let dailyThinkingGoalMinutes: Int? = record["dailyThinkingGoalMinutes"]
        let remoteUpdatedAt: Date? = record["updatedAt"]
        guard let name, let motivationsRaw, let focusCategoriesRaw, let selectedSiteIds else { return }

        // Last-writer-wins: keep this device's copy if it was edited more recently, and send it back.
        guard SyncMerge.adoptsRemote(localEditedAt: profileUpdatedAt, remoteEditedAt: remoteUpdatedAt ?? SyncMerge.neverEdited) else {
            cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType)
            return
        }

        isApplyingRemoteChange = true
        self.name = name
        self.motivations = Set(motivationsRaw.compactMap(Motivation.init(rawValue:)))
        if let aiUsageStylesRaw {
            self.aiUsageStyles = Set(aiUsageStylesRaw.compactMap(AIUsageStyle.init(rawValue:)))
        }
        self.focusCategories = Set(focusCategoriesRaw.compactMap(ActivityCategory.init(rawValue:)))
        self.selectedSiteIds = Set(selectedSiteIds)
        if let dailyThinkingGoalMinutes {
            self.dailyThinkingGoalMinutes = dailyThinkingGoalMinutes
        }
        profileUpdatedAt = remoteUpdatedAt ?? SyncMerge.neverEdited
        isApplyingRemoteChange = false
        persist()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        [(Self.cloudRecordID, Self.cloudRecordType)]
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        // Single fixed-ID record — nothing to remove locally; the next local change re-creates it.
    }
}
