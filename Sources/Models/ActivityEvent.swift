import Foundation

// Title/subtitle/icon are baked in at log time (by ActivityStore's log* methods) rather than
// computed from `kind` at render time — keeps the timeline view a dumb list renderer and keeps
// all the "what does a blocked-ChatGPT row look like" decisions in one place.
struct ActivityEvent: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case blocked
        case attempted
        case allowed
        case manualSolve
        case deepWorkCompleted
        case focusSessionCompleted

        // manualSolve/deepWorkCompleted/focusSessionCompleted all represent "did work without
        // AI" — the heatmap and challenge progress count all three together rather than just
        // manualSolve, since a completed focus session is just as much evidence of manual work.
        var isManualWork: Bool {
            self == .manualSolve || self == .deepWorkCompleted || self == .focusSessionCompleted
        }
    }

    let id: UUID
    let timestamp: Date
    let kind: Kind
    let title: String
    let subtitle: String?
    let iconName: String
    var category: ActivityCategory?
}
