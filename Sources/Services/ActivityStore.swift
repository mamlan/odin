import Foundation
import CloudKit

@MainActor
final class ActivityStore: ObservableObject {
    @Published private(set) var events: [ActivityEvent] = []
    weak var cloudSync: CloudSyncService?
    // Separate from `events` and never trimmed — permanent milestone badges ("100 Blocks",
    // "1000 Manual Problems") need a lifetime count that survives the 60-day event trim below.
    // Keyed by ActivityEvent.Kind.rawValue since Codable dictionaries need a String key.
    @Published private(set) var allTimeCounts: [String: Int] = [:]
    // Same idea, keyed by ActivityCategory.rawValue — only incremented for manual-work events
    // that carry a category, backs category-specific badges like "Beat ChatGPT" (Programming)
    // and the per-category skill levels (SkillLevelCatalog) shown in Profile.
    @Published private(set) var allTimeCategoryCounts: [String: Int] = [:]
    // Set when a category's count crosses a SkillLevelCatalog threshold, so Home can show a
    // one-time "leveled up" banner. Cleared by dismissSkillLevelUpNotice().
    @Published private(set) var justLeveledUpCategory: ActivityCategory?

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let eventsKey = "rethink.activityEvents"
    private static let allTimeCountsKey = "rethink.activityAllTimeCounts"
    private static let allTimeCategoryCountsKey = "rethink.activityAllTimeCategoryCounts"
    private static let justLeveledUpKey = "rethink.activityJustLeveledUpCategory"
    // Bounds local storage — the timeline only ever shows "today," and stats/heatmap only look
    // back 30 days, so nothing needs events older than that.
    private static let retentionDays = 60

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar

        if let data = defaults.data(forKey: Self.eventsKey),
           let decoded = try? JSONDecoder().decode([ActivityEvent].self, from: data) {
            events = decoded
        }
        if let data = defaults.data(forKey: Self.allTimeCountsKey),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            allTimeCounts = decoded
        }
        if let data = defaults.data(forKey: Self.allTimeCategoryCountsKey),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            allTimeCategoryCounts = decoded
        }
        if let raw = defaults.string(forKey: Self.justLeveledUpKey) {
            justLeveledUpCategory = ActivityCategory(rawValue: raw)
        }
        trimOldEvents()
    }

    func dismissSkillLevelUpNotice() {
        justLeveledUpCategory = nil
        defaults.removeObject(forKey: Self.justLeveledUpKey)
    }

    func allTimeCount(kind: ActivityEvent.Kind) -> Int {
        allTimeCounts[kind.rawValue] ?? 0
    }

    func allTimeManualWorkCount() -> Int {
        [ActivityEvent.Kind.manualSolve, .deepWorkCompleted, .focusSessionCompleted]
            .reduce(0) { $0 + allTimeCount(kind: $1) }
    }

    func allTimeCount(category: ActivityCategory) -> Int {
        allTimeCategoryCounts[category.rawValue] ?? 0
    }

    func logBlocked(siteId: String) {
        log(kind: .blocked, title: "Blocked \(AISiteCatalog.displayName(for: siteId))", subtitle: nil, iconName: "hand.raised.fill")
    }

    func logAttempted(siteId: String) {
        log(kind: .attempted, title: "Attempted \(AISiteCatalog.displayName(for: siteId))", subtitle: nil, iconName: "exclamationmark.circle.fill")
    }

    // ThinkFirstReflectionView's outcome when tapping "I need this" on the real iOS block screen
    // completes the guided prompts and chooses to continue — distinct from logAllowed (which
    // covers the in-app "Log AI use" path) since we never learn which specific app/site was
    // involved here (Apple keeps the shielded token opaque), only what was typed in the prompts.
    func logThinkFirstCompleted(bestGuess: String) {
        log(
            kind: .allowed,
            title: "Thought it through before opening an AI app",
            subtitle: "Best guess: \(bestGuess)",
            iconName: "checkmark.circle.fill"
        )
    }

    // The other branch of that same flow — the prompts talked them out of it. This is real
    // problem-solving (they answered "what's your best guess" and then decided that was enough),
    // so it's logged as manual work, not merely "declined AI."
    func logThinkFirstResolvedWithoutAI(bestGuess: String, category: ActivityCategory?) {
        log(
            kind: .manualSolve,
            title: "Figured it out without AI",
            subtitle: bestGuess,
            iconName: "brain.head.profile",
            category: category
        )
    }

    // `hypothesis` is the required self-explanation LogAIUseSheet now collects before any AI use
    // is logged ("what have you tried, or what's your best guess?") — carried into the timeline
    // subtitle so the record of *why* it was allowed also shows what thinking happened first.
    func logAllowed(siteId: String, reason: String, hypothesis: String) {
        log(
            kind: .allowed,
            title: "Allowed \(AISiteCatalog.displayName(for: siteId))",
            subtitle: "\(reason) · Tried: \(hypothesis)",
            iconName: "checkmark.circle.fill"
        )
    }

    func logManualSolve(_ description: String, category: ActivityCategory?) {
        log(kind: .manualSolve, title: description, subtitle: nil, iconName: "brain.head.profile", category: category)
    }

    func logDeepWorkCompleted(minutes: Int, category: ActivityCategory?) {
        log(kind: .deepWorkCompleted, title: "Completed \(minutes)-minute deep work session", subtitle: nil, iconName: "timer", category: category)
    }

    func logFocusSessionCompleted(reason: FocusReason, minutes: Int, category: ActivityCategory?) {
        log(
            kind: .focusSessionCompleted,
            title: "Completed \(minutes)-minute focus session",
            subtitle: "Reason: \(reason.rawValue)",
            iconName: "target",
            category: category
        )
    }

    func events(forDay dayKey: String) -> [ActivityEvent] {
        events
            .filter { UsageStore.dayKey(for: $0.timestamp, calendar: calendar) == dayKey }
            .sorted { $0.timestamp < $1.timestamp }
    }

    func events(forLastDays days: Int) -> [ActivityEvent] {
        guard let cutoff = calendar.date(byAdding: .day, value: -days + 1, to: startOfToday) else { return [] }
        return events.filter { $0.timestamp >= cutoff }
    }

    func count(kind: ActivityEvent.Kind, forLastDays days: Int) -> Int {
        events(forLastDays: days).filter { $0.kind == kind }.count
    }

    func manualWorkCount(forLastDays days: Int, category: ActivityCategory? = nil) -> Int {
        events(forLastDays: days).filter { $0.kind.isManualWork && (category == nil || $0.category == category) }.count
    }

    func manualWorkCount(since date: Date, category: ActivityCategory? = nil) -> Int {
        events.filter { $0.timestamp >= date && $0.kind.isManualWork && (category == nil || $0.category == category) }.count
    }

    /// Every touchpoint with an AI site — blocked, attempted, or allowed — as a proxy for
    /// "AI opens" since there's no separate app-open event.
    func interactionCount(forLastDays days: Int) -> Int {
        events(forLastDays: days).filter { $0.kind == .blocked || $0.kind == .attempted || $0.kind == .allowed }.count
    }

    func categoryTotals(forLastDays days: Int) -> [ActivityCategory: Int] {
        events(forLastDays: days).reduce(into: [:]) { totals, event in
            guard let category = event.category else { return }
            totals[category, default: 0] += 1
        }
    }

    private var startOfToday: Date {
        calendar.startOfDay(for: Date())
    }

    /// Replaces all events/counts with a plausible spread across the last 14 days — enough for
    /// the timeline, contribution calendar, and category heatmap to look lived-in. Backdated
    /// timestamps can't go through `log(...)`, which always stamps `Date()`. Dev/demo convenience
    /// data only — intentionally not staged to CloudKit (see `log` for the real sync path).
    func seedDemoData() {
        var rng = SeededGenerator(seed: 918273)
        var newEvents: [ActivityEvent] = []
        var newAllTimeCounts: [String: Int] = [:]
        var newCategoryCounts: [String: Int] = [:]

        for offset in 0..<14 {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: startOfToday) else { continue }
            let manualCount = Int.random(in: 0...2, using: &rng)
            for _ in 0..<manualCount {
                let category = ActivityCategory.allCases.randomElement(using: &rng)
                let hour = Int.random(in: 9...21, using: &rng)
                let timestamp = calendar.date(byAdding: .hour, value: hour, to: dayStart) ?? dayStart
                let kind: ActivityEvent.Kind = Bool.random(using: &rng) ? .manualSolve : .focusSessionCompleted
                let title = kind == .manualSolve
                    ? "Solved a \(category?.rawValue.lowercased() ?? "programming") problem manually"
                    : "Completed a 60-minute focus session"
                newEvents.append(ActivityEvent(
                    id: UUID(),
                    timestamp: timestamp,
                    kind: kind,
                    title: title,
                    subtitle: kind == .focusSessionCompleted ? "Reason: \(FocusReason.allCases.randomElement(using: &rng)?.rawValue ?? "Stuck")" : nil,
                    iconName: kind == .manualSolve ? "brain.head.profile" : "target",
                    category: category
                ))
                newAllTimeCounts[kind.rawValue, default: 0] += 1
                if let category {
                    newCategoryCounts[category.rawValue, default: 0] += 1
                }
            }

            if offset < 7, Int.random(in: 0...2, using: &rng) == 0 {
                let hour = Int.random(in: 8...20, using: &rng)
                let timestamp = calendar.date(byAdding: .hour, value: hour, to: dayStart) ?? dayStart
                newEvents.append(ActivityEvent(
                    id: UUID(), timestamp: timestamp, kind: .blocked,
                    title: "Blocked ChatGPT", subtitle: nil, iconName: "hand.raised.fill", category: nil
                ))
                newAllTimeCounts[ActivityEvent.Kind.blocked.rawValue, default: 0] += 1
            }
        }

        events = newEvents.sorted { $0.timestamp < $1.timestamp }
        allTimeCounts = newAllTimeCounts
        allTimeCategoryCounts = newCategoryCounts
        justLeveledUpCategory = nil
        defaults.removeObject(forKey: Self.justLeveledUpKey)
        persist()
        persistAllTimeCounts()
    }

    private func log(kind: ActivityEvent.Kind, title: String, subtitle: String?, iconName: String, category: ActivityCategory? = nil) {
        let event = ActivityEvent(
            id: UUID(),
            timestamp: Date(),
            kind: kind,
            title: title,
            subtitle: subtitle,
            iconName: iconName,
            category: category
        )
        events.append(event)
        allTimeCounts[kind.rawValue, default: 0] += 1
        if let category {
            let levelBefore = SkillLevelCatalog.level(for: allTimeCategoryCounts[category.rawValue] ?? 0)
            allTimeCategoryCounts[category.rawValue, default: 0] += 1
            let levelAfter = SkillLevelCatalog.level(for: allTimeCategoryCounts[category.rawValue] ?? 0)
            if levelAfter > levelBefore {
                justLeveledUpCategory = category
                defaults.set(category.rawValue, forKey: Self.justLeveledUpKey)
            }
        }
        trimOldEvents()
        persist()
        persistAllTimeCounts()
        cloudSync?.markChanged(recordID: event.cloudRecordID, recordType: ActivityEvent.cloudRecordType)
        cloudSync?.markChanged(recordID: Self.countsRecordID, recordType: Self.countsRecordType)
    }

    private func trimOldEvents() {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays, to: startOfToday) else { return }
        events.removeAll { $0.timestamp < cutoff }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(events) else { return }
        defaults.set(data, forKey: Self.eventsKey)
    }

    private func persistAllTimeCounts() {
        if let data = try? JSONEncoder().encode(allTimeCounts) {
            defaults.set(data, forKey: Self.allTimeCountsKey)
        }
        if let data = try? JSONEncoder().encode(allTimeCategoryCounts) {
            defaults.set(data, forKey: Self.allTimeCategoryCountsKey)
        }
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — two record shapes in one store:
// ActivityEvent per event (list; only the last 60 days exist), plus one fixed-ID ActivityCounts
// record holding the lifetime counters. The counters can't be recomputed from events (they outlive
// the 60-day trim), so they sync on their own — that's what keeps skill levels and "all-time" totals
// across a reinstall. Counters only ever grow, so they merge per key by maximum (SyncMerge.counts).

extension ActivityEvent {
    static let cloudRecordType: CKRecord.RecordType = "ActivityEvent"

    var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["timestamp"] = timestamp
        record["kind"] = kind.rawValue
        record["title"] = title
        if let subtitle { record["subtitle"] = subtitle }
        record["iconName"] = iconName
        if let category { record["category"] = category.rawValue }
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let timestamp: Date? = record["timestamp"]
        let kindRaw: String? = record["kind"]
        let title: String? = record["title"]
        let subtitle: String? = record["subtitle"]
        let iconName: String? = record["iconName"]
        let categoryRaw: String? = record["category"]
        guard
            let timestamp, let kindRaw, let kind = Kind(rawValue: kindRaw),
            let title, let iconName,
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        self.init(id: id, timestamp: timestamp, kind: kind, title: title, subtitle: subtitle, iconName: iconName, category: categoryRaw.flatMap(ActivityCategory.init(rawValue:)))
    }
}

extension ActivityStore: CloudSyncable {
    static let countsRecordType: CKRecord.RecordType = "ActivityCounts"
    fileprivate static var countsRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "ActivityCounts", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        if recordID == Self.countsRecordID { return makeCountsCloudRecord() }
        return events.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        events.map { ($0.cloudRecordID, ActivityEvent.cloudRecordType) }
            + [(Self.countsRecordID, Self.countsRecordType)]
    }

    private func makeCountsCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.countsRecordType, recordID: Self.countsRecordID)
        if let data = try? JSONEncoder().encode(allTimeCounts) { record["allTimeCounts"] = data }
        if let data = try? JSONEncoder().encode(allTimeCategoryCounts) { record["allTimeCategoryCounts"] = data }
        return record
    }

    private func applyCountsCloudRecord(_ record: CKRecord) {
        let kindData: Data? = record["allTimeCounts"]
        let categoryData: Data? = record["allTimeCategoryCounts"]
        let remoteKinds = kindData.flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        let remoteCategories = categoryData.flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]

        let mergedKinds = SyncMerge.counts(local: allTimeCounts, remote: remoteKinds)
        let mergedCategories = SyncMerge.counts(local: allTimeCategoryCounts, remote: remoteCategories)
        allTimeCounts = mergedKinds
        allTimeCategoryCounts = mergedCategories
        persistAllTimeCounts()
        // This device had counts the server didn't — send the merged result back.
        if mergedKinds != remoteKinds || mergedCategories != remoteCategories {
            cloudSync?.markChanged(recordID: Self.countsRecordID, recordType: Self.countsRecordType)
        }
    }

    func applyCloudRecord(_ record: CKRecord) {
        if record.recordID == Self.countsRecordID {
            applyCountsCloudRecord(record)
            return
        }
        guard let incoming = ActivityEvent(cloudRecord: record) else { return }
        if let index = events.firstIndex(where: { $0.id == incoming.id }) {
            events[index] = incoming
        } else {
            events.append(incoming)
        }
        persist()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        guard recordID != Self.countsRecordID else { return }
        events.removeAll { $0.cloudRecordID == recordID }
        persist()
    }
}
