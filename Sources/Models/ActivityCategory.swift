import Foundation

// Tags manual/deep-work activity for the Stats heatmap. Deliberately small and flat (no
// subcategories) — this only needs to answer "what kind of work am I doing without AI," not
// replace a real task tracker.
enum ActivityCategory: String, CaseIterable, Codable, Identifiable {
    case programming = "Programming"
    case writing = "Writing"
    case math = "Math"
    case research = "Research"
    case planning = "Planning"

    var id: String { rawValue }
}
