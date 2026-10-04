import Foundation

struct FocusSession: Codable, Identifiable, Equatable {
    let id: UUID
    let startedAt: Date
    let durationMinutes: Int
    let reason: FocusReason
    var category: ActivityCategory?
    var kind: FocusSessionKind = .thinkFirst

    var endsAt: Date {
        Calendar.current.date(byAdding: .minute, value: durationMinutes, to: startedAt) ?? startedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, startedAt, durationMinutes, reason, category, kind
    }

    init(id: UUID, startedAt: Date, durationMinutes: Int, reason: FocusReason, category: ActivityCategory? = nil, kind: FocusSessionKind = .thinkFirst) {
        self.id = id
        self.startedAt = startedAt
        self.durationMinutes = durationMinutes
        self.reason = reason
        self.category = category
        self.kind = kind
    }

    // Tolerant decode: sessions persisted before `kind` existed default to .thinkFirst, the only
    // kind that could have created them at the time.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        durationMinutes = try container.decode(Int.self, forKey: .durationMinutes)
        reason = try container.decode(FocusReason.self, forKey: .reason)
        category = try container.decodeIfPresent(ActivityCategory.self, forKey: .category)
        kind = try container.decodeIfPresent(FocusSessionKind.self, forKey: .kind) ?? .thinkFirst
    }
}
