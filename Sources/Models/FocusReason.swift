import Foundation

enum FocusReason: String, CaseIterable, Codable, Identifiable {
    case stuck = "Stuck"
    case research = "Research"
    case debugging = "Debugging"
    case grammar = "Grammar"
    case other = "Other"

    var id: String { rawValue }
}
