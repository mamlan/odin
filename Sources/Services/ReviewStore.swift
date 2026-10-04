import Foundation

// Surfaces one past journal entry or manual-solve log at a time for retrieval practice — see
// ReviewItem for the research this is based on. Deliberately simple scheduling: not real spaced
// repetition (no per-item interval that grows on success), just "oldest eligible, unreviewed item
// first," so nothing sits unreviewed forever. A proper SM-2-style scheduler would be a fast-follow
// if this turns out to matter more than the simple queue.
@MainActor
final class ReviewStore: ObservableObject {
    @Published private(set) var reviewedIds: Set<String> = []

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let reviewedIdsKey = "rethink.review.reviewedIds"
    // Items must "age" before they're eligible — recalling something you wrote an hour ago is
    // just rereading, not retrieval practice. The spaced-practice literature calls for real time
    // between encoding and retrieval.
    static let minimumAgeDays = 3

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        reviewedIds = Set(defaults.stringArray(forKey: Self.reviewedIdsKey) ?? [])
    }

    func nextItem(journalStore: JournalStore, activityStore: ActivityStore) -> ReviewItem? {
        candidates(journalStore: journalStore, activityStore: activityStore)
            .filter { !reviewedIds.contains($0.id) }
            .min { $0.date < $1.date }
    }

    func markReviewed(_ item: ReviewItem) {
        reviewedIds.insert(item.id)
        persist()
    }

    private func candidates(journalStore: JournalStore, activityStore: ActivityStore) -> [ReviewItem] {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.minimumAgeDays, to: Date()) else { return [] }

        let journalItems: [ReviewItem] = journalStore.sortedEntries.compactMap { entry in
            let body = entry.body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, entry.createdAt <= cutoff else { return nil }
            return ReviewItem(
                id: "journal-\(entry.id.uuidString)",
                date: entry.createdAt,
                prompt: "On \(Self.displayDate(entry.createdAt)) you wrote \u{201C}\(entry.title)\u{201D}. What was that about?",
                category: nil,
                answer: body
            )
        }

        // Only .manualSolve carries real user-authored text — deepWorkCompleted/
        // focusSessionCompleted titles are auto-generated ("Completed 45-minute focus session")
        // and there's nothing to genuinely recall about them.
        let activityItems: [ReviewItem] = activityStore.events
            .filter { $0.kind == .manualSolve && $0.timestamp <= cutoff }
            .map { event in
                let categoryNote = event.category.map { " (\($0.rawValue))" } ?? ""
                return ReviewItem(
                    id: "activity-\(event.id.uuidString)",
                    date: event.timestamp,
                    prompt: "On \(Self.displayDate(event.timestamp)) you logged something you solved\(categoryNote). What was it?",
                    category: event.category,
                    answer: event.title
                )
            }

        return journalItems + activityItems
    }

    private func persist() {
        defaults.set(Array(reviewedIds), forKey: Self.reviewedIdsKey)
    }

    private static func displayDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}
