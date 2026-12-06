import Foundation

enum JournalCategory: String, Codable, CaseIterable, Identifiable, Hashable {
    case reflections = "Reflections"
    case challenges = "Challenges"
    case notes = "Notes"

    var id: String { rawValue }
}

// One freeform or guided-prompt entry. Replaces the old one-fixed-entry-per-day shape (three
// always-present fields keyed by day) — multiple entries on the same day are now normal, each
// with its own title/category, matching a real journal rather than a single daily form.
struct JournalEntry: Codable, Identifiable, Hashable {
    /// The entry onboarding saves.
    static let firstThoughtTitle = "My first thought"

    let id: UUID
    let day: String
    var title: String
    var body: String
    var category: JournalCategory
    var createdAt: Date
}
