import Foundation

struct XPAward: Codable, Equatable {
    let id: UUID
    let date: Date
    let amount: Int
    let reason: String

    enum CodingKeys: String, CodingKey {
        case id, date, amount, reason
    }

    init(id: UUID = UUID(), date: Date, amount: Int, reason: String) {
        self.id = id
        self.date = date
        self.amount = amount
        self.reason = reason
    }

    // Tolerant decode: awards persisted before `id` existed (pre-CloudKit-sync) get a fresh UUID —
    // they only need stable identity going forward, same pattern as FocusSessionRecord.kind.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        date = try container.decode(Date.self, forKey: .date)
        amount = try container.decode(Int.self, forKey: .amount)
        reason = try container.decode(String.self, forKey: .reason)
    }
}
