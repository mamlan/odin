import Foundation
import CloudKit

@MainActor
final class AssessmentStore: ObservableObject {
    @Published private(set) var results: [AssessmentResult] = []
    // Hand-authored items only (verbal/problem-solving/reading) — procedural items never repeat
    // by construction, so there's nothing to track for quantitative/spatial.
    @Published private(set) var shownBankItemIds: Set<String> = []
    // shownBankItemIds stays local-only (no-repeat tracking, low stakes if desynced, per plan).
    weak var cloudSync: CloudSyncService?

    private let defaults: UserDefaults
    private static let resultsKey = "rethink.assessment.results"
    private static let shownIdsKey = "rethink.assessment.shownBankItemIds"
    static let cooldownDays = 30

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.resultsKey),
           let decoded = try? JSONDecoder().decode([AssessmentResult].self, from: data) {
            results = decoded
        }
        shownBankItemIds = Set(defaults.stringArray(forKey: Self.shownIdsKey) ?? [])
    }

    var latestResult: AssessmentResult? {
        results.max { $0.date < $1.date }
    }

    var isEligibleForRetest: Bool {
        guard let latest = latestResult,
              let cooldownEnd = Calendar.current.date(byAdding: .day, value: Self.cooldownDays, to: latest.date) else { return true }
        return Date() >= cooldownEnd
    }

    var daysUntilEligible: Int {
        guard let latest = latestResult,
              let cooldownEnd = Calendar.current.date(byAdding: .day, value: Self.cooldownDays, to: latest.date) else { return 0 }
        return max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: cooldownEnd).day ?? 0)
    }

    /// Fresh battery: `itemsPerDomain` items each for verbal/quantitative/spatial/problem-solving,
    /// plus one full reading passage (a partial passage isn't meaningful, so it's always all 3 of
    /// its questions regardless of tier). Quick = 1 per domain (5 items); Full = 3 per domain (15).
    func assembleBattery(tier: AssessmentTier) -> [AssessmentItem] {
        let itemsPerDomain = tier == .quick ? 1 : 3
        var items: [AssessmentItem] = []

        items += pickBankItems(AssessmentItemBank.verbal, count: itemsPerDomain)
            .map { toAssessmentItem($0, domain: .verbal) }
        items += pickBankItems(AssessmentItemBank.problemSolving, count: itemsPerDomain)
            .map { toAssessmentItem($0, domain: .problemSolving) }

        let seedBase = Int(Date().timeIntervalSince1970)
        items += (0..<itemsPerDomain).map { AssessmentItemGenerator.quantitativeItem(seed: seedBase + $0) }
        items += (0..<itemsPerDomain).map { AssessmentItemGenerator.spatialItem(seed: seedBase + 500 + $0) }

        if let passage = pickReadingPassage() {
            items += passage.questions.map { toAssessmentItem($0, domain: .readingComprehension, passage: passage.text) }
        }

        markShown(items)
        return items.shuffled()
    }

    func recordResult(tier: AssessmentTier, responses: [(item: AssessmentItem, wasCorrect: Bool)]) {
        var correctByDomain: [AssessmentDomain: Int] = [:]
        var totalByDomain: [AssessmentDomain: Int] = [:]
        for response in responses {
            totalByDomain[response.item.domain, default: 0] += 1
            if response.wasCorrect { correctByDomain[response.item.domain, default: 0] += 1 }
        }

        var domainScores: [String: Double] = [:]
        for (domain, total) in totalByDomain where total > 0 {
            let correct = correctByDomain[domain] ?? 0
            domainScores[domain.rawValue] = (Double(correct) / Double(total)) * 100
        }

        let result = AssessmentResult(id: UUID(), date: Date(), tier: tier, domainScores: domainScores)
        results.append(result)
        persistResults()
        cloudSync?.markChanged(recordID: result.cloudRecordID, recordType: AssessmentResult.cloudRecordType)
        Analytics.track(.assessmentCompleted, ["tier": tier.rawValue, "composite_decile": Int(result.composite / 10) * 10])
    }

    /// Replaces saved results with two plausible snapshots — one ~18 days ago, one today — so
    /// Reasoning's trend chart and retake-cooldown copy both have something real to show.
    /// Dev/demo convenience data only — intentionally not staged to CloudKit (see `recordResult`).
    func seedDemoData() {
        let calendar = Calendar.current
        let earlierDate = calendar.date(byAdding: .day, value: -18, to: Date()) ?? Date()
        let earlier = AssessmentResult(id: UUID(), date: earlierDate, tier: .quick, domainScores: [
            AssessmentDomain.verbal.rawValue: 60,
            AssessmentDomain.quantitative.rawValue: 70,
            AssessmentDomain.spatial.rawValue: 50,
            AssessmentDomain.readingComprehension.rawValue: 67,
            AssessmentDomain.problemSolving.rawValue: 40,
        ])
        let recent = AssessmentResult(id: UUID(), date: Date(), tier: .full, domainScores: [
            AssessmentDomain.verbal.rawValue: 80,
            AssessmentDomain.quantitative.rawValue: 73,
            AssessmentDomain.spatial.rawValue: 67,
            AssessmentDomain.readingComprehension.rawValue: 83,
            AssessmentDomain.problemSolving.rawValue: 60,
        ])
        results = [earlier, recent]
        shownBankItemIds = []
        persistResults()
        persistShownIds()
    }

    // MARK: Bank item selection (no-repeat until the pool is exhausted, then reset)

    private func pickBankItems(_ pool: [AssessmentItemBank.VerbalItem], count: Int) -> [AssessmentItemBank.VerbalItem] {
        var unseen = pool.filter { !shownBankItemIds.contains($0.id) }
        if unseen.count < count {
            // Exhausted the pool — reset tracking for this pool rather than repeating within the
            // same session, so the very next battery starts fresh again.
            shownBankItemIds.subtract(pool.map(\.id))
            unseen = pool
        }
        return Array(unseen.shuffled().prefix(count))
    }

    private func pickBankItems(_ pool: [AssessmentItemBank.ProblemSolvingItem], count: Int) -> [AssessmentItemBank.ProblemSolvingItem] {
        var unseen = pool.filter { !shownBankItemIds.contains($0.id) }
        if unseen.count < count {
            shownBankItemIds.subtract(pool.map(\.id))
            unseen = pool
        }
        return Array(unseen.shuffled().prefix(count))
    }

    private func pickReadingPassage() -> AssessmentItemBank.ReadingPassage? {
        let pool = AssessmentItemBank.readingPassages
        guard !pool.isEmpty else { return nil }
        let unseen = pool.filter { !shownBankItemIds.contains($0.id) }
        if let passage = unseen.randomElement() { return passage }
        shownBankItemIds.subtract(pool.map(\.id))
        return pool.randomElement()
    }

    private func markShown(_ items: [AssessmentItem]) {
        for item in items { shownBankItemIds.insert(item.id) }
        persistShownIds()
    }

    // MARK: Conversion — bank items (fixed correctIndex: 0) get their choices shuffled once per
    // presentation, same helper the procedural generator uses, so the answer isn't always in the
    // same slot.

    private func toAssessmentItem(_ item: AssessmentItemBank.VerbalItem, domain: AssessmentDomain, passage: String? = nil) -> AssessmentItem {
        let (choices, correctIndex) = AssessmentItemGenerator.shuffle(choices: item.choices, correctIndex: item.correctIndex, seed: item.id.hashValue)
        return AssessmentItem(id: item.id, domain: domain, prompt: item.prompt, passage: passage, sequence: [], textChoices: choices, shapeChoices: [], correctIndex: correctIndex)
    }

    private func toAssessmentItem(_ item: AssessmentItemBank.ProblemSolvingItem, domain: AssessmentDomain) -> AssessmentItem {
        let (choices, correctIndex) = AssessmentItemGenerator.shuffle(choices: item.choices, correctIndex: item.correctIndex, seed: item.id.hashValue)
        return AssessmentItem(id: item.id, domain: domain, prompt: item.prompt, passage: nil, sequence: [], textChoices: choices, shapeChoices: [], correctIndex: correctIndex)
    }

    private func persistResults() {
        guard let data = try? JSONEncoder().encode(results) else { return }
        defaults.set(data, forKey: Self.resultsKey)
    }

    private func persistShownIds() {
        defaults.set(Array(shownBankItemIds), forKey: Self.shownIdsKey)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — domainScores is a Dictionary, which
// isn't a CKRecordValueProtocol type directly, so it round-trips as JSON-encoded Data.

extension AssessmentResult {
    static let cloudRecordType: CKRecord.RecordType = "AssessmentResult"

    var cloudRecordID: CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: cloudRecordID)
        record["date"] = date
        record["tier"] = tier.rawValue
        if let domainScoresData = try? JSONEncoder().encode(domainScores) { record["domainScores"] = domainScoresData }
        return record
    }

    init?(cloudRecord record: CKRecord) {
        let date: Date? = record["date"]
        let tierRaw: String? = record["tier"]
        let domainScoresData: Data? = record["domainScores"]
        guard
            let date, let tierRaw, let tier = AssessmentTier(rawValue: tierRaw),
            let domainScoresData,
            let domainScores = try? JSONDecoder().decode([String: Double].self, from: domainScoresData),
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        self.init(id: id, date: date, tier: tier, domainScores: domainScores)
    }
}

extension AssessmentStore: CloudSyncable {
    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        results.first { $0.cloudRecordID == recordID }?.makeCloudRecord()
    }

    func applyCloudRecord(_ record: CKRecord) {
        guard let incoming = AssessmentResult(cloudRecord: record) else { return }
        if let index = results.firstIndex(where: { $0.id == incoming.id }) {
            results[index] = incoming
        } else {
            results.append(incoming)
        }
        persistResults()
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        results.removeAll { $0.cloudRecordID == recordID }
        persistResults()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        results.map { ($0.cloudRecordID, AssessmentResult.cloudRecordType) }
    }
}
