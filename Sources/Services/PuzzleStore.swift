import Foundation
import CloudKit

@MainActor
final class PuzzleStore: ObservableObject {
    @Published private(set) var solvedToday: Bool
    @Published private(set) var streak: Int
    @Published private(set) var longestStreak: Int
    weak var cloudSync: CloudSyncService?

    private var lastSolvedDay: String
    private let defaults: UserDefaults
    private let calendar: Calendar

    private static let lastSolvedDayKey = "rethink.puzzle.lastSolvedDay"
    private static let streakKey = "rethink.puzzle.streak"
    private static let longestStreakKey = "rethink.puzzle.longestStreak"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar

        let today = UsageStore.dayKey(for: Date(), calendar: calendar)
        lastSolvedDay = defaults.string(forKey: Self.lastSolvedDayKey) ?? ""
        solvedToday = lastSolvedDay == today
        streak = defaults.integer(forKey: Self.streakKey)
        longestStreak = defaults.integer(forKey: Self.longestStreakKey)
    }

    var todaysPuzzle: Puzzle {
        Self.puzzle(for: Date(), calendar: calendar)
    }

    static func puzzle(for date: Date, calendar: Calendar) -> Puzzle {
        let epoch = calendar.date(from: DateComponents(year: 2020, month: 1, day: 1)) ?? date
        let daysSinceEpoch = calendar.dateComponents([.day], from: epoch, to: date).day ?? 0
        let count = PuzzleBank.all.count
        let index = ((daysSinceEpoch % count) + count) % count
        return PuzzleBank.all[index]
    }

    @discardableResult
    func submitAnswer(_ text: String) -> Bool {
        guard !solvedToday else { return true }
        guard PuzzleAnswerMatcher.isCorrect(text, for: todaysPuzzle) else { return false }
        markSolvedToday()
        return true
    }

    private func markSolvedToday() {
        let today = UsageStore.dayKey(for: Date(), calendar: calendar)
        solvedToday = true

        if let yesterday = calendar.date(byAdding: .day, value: -1, to: Date()),
           lastSolvedDay == UsageStore.dayKey(for: yesterday, calendar: calendar) {
            streak += 1
        } else {
            streak = 1
        }

        longestStreak = max(longestStreak, streak)
        lastSolvedDay = today

        defaults.set(lastSolvedDay, forKey: Self.lastSolvedDayKey)
        defaults.set(streak, forKey: Self.streakKey)
        defaults.set(longestStreak, forKey: Self.longestStreakKey)
        cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — one fixed-ID record, this store's
// scalar-state shape per the approved plan.

extension PuzzleStore: CloudSyncable {
    static let cloudRecordType: CKRecord.RecordType = "PuzzleState"
    static var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "PuzzleState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard recordID == Self.cloudRecordID else { return nil }
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["streak"] = streak
        record["longestStreak"] = longestStreak
        record["lastSolvedDay"] = lastSolvedDay
        return record
    }

    // Merged, not overwritten (see SyncMerge.puzzle): a device that hasn't solved lately can't pull
    // someone's streak back down, and a device that knows more sends it back.
    func applyCloudRecord(_ record: CKRecord) {
        guard record.recordID == Self.cloudRecordID else { return }
        let streak: Int? = record["streak"]
        let longestStreak: Int? = record["longestStreak"]
        let lastSolvedDay: String? = record["lastSolvedDay"]
        guard let streak, let longestStreak, let lastSolvedDay else { return }

        let remote = SyncMerge.PuzzleProgress(streak: streak, longestStreak: longestStreak, lastSolvedDay: lastSolvedDay)
        let local = SyncMerge.PuzzleProgress(streak: self.streak, longestStreak: self.longestStreak, lastSolvedDay: self.lastSolvedDay)
        let merged = SyncMerge.puzzle(local: local, remote: remote)

        self.streak = merged.streak
        self.longestStreak = merged.longestStreak
        self.lastSolvedDay = merged.lastSolvedDay
        self.solvedToday = merged.lastSolvedDay == UsageStore.dayKey(for: Date(), calendar: calendar)

        defaults.set(merged.lastSolvedDay, forKey: Self.lastSolvedDayKey)
        defaults.set(merged.streak, forKey: Self.streakKey)
        defaults.set(merged.longestStreak, forKey: Self.longestStreakKey)
        if merged != remote { cloudSync?.markChanged(recordID: Self.cloudRecordID, recordType: Self.cloudRecordType) }
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        [(Self.cloudRecordID, Self.cloudRecordType)]
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        // Single fixed-ID record — nothing to remove locally; the next local change re-creates it.
    }
}
