import Foundation

// A finished session, kept for stats (deep work minutes, average uninterrupted focus, etc.)
// after the live FocusSession is cleared. `actualMinutes` can be less than `plannedMinutes` if
// the user ended the session early.
struct FocusSessionRecord: Codable, Identifiable {
    let id: UUID
    let completedAt: Date
    let reason: FocusReason
    let category: ActivityCategory?
    let plannedMinutes: Int
    let actualMinutes: Int
    let wasFullyCompleted: Bool
    var kind: FocusSessionKind = .thinkFirst

    enum CodingKeys: String, CodingKey {
        case id, completedAt, reason, category, plannedMinutes, actualMinutes, wasFullyCompleted, kind
    }

    init(id: UUID, completedAt: Date, reason: FocusReason, category: ActivityCategory?, plannedMinutes: Int, actualMinutes: Int, wasFullyCompleted: Bool, kind: FocusSessionKind = .thinkFirst) {
        self.id = id
        self.completedAt = completedAt
        self.reason = reason
        self.category = category
        self.plannedMinutes = plannedMinutes
        self.actualMinutes = actualMinutes
        self.wasFullyCompleted = wasFullyCompleted
        self.kind = kind
    }

    // Tolerant decode: records persisted before `kind` existed default to .thinkFirst, the only
    // kind that could have created them at the time.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        completedAt = try container.decode(Date.self, forKey: .completedAt)
        reason = try container.decode(FocusReason.self, forKey: .reason)
        category = try container.decodeIfPresent(ActivityCategory.self, forKey: .category)
        plannedMinutes = try container.decode(Int.self, forKey: .plannedMinutes)
        actualMinutes = try container.decode(Int.self, forKey: .actualMinutes)
        wasFullyCompleted = try container.decode(Bool.self, forKey: .wasFullyCompleted)
        kind = try container.decodeIfPresent(FocusSessionKind.self, forKey: .kind) ?? .thinkFirst
    }
}
