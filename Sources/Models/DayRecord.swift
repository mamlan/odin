import Foundation

// One completed day's worth of history — enough to classify it for the contribution calendar
// (DayStatus) without re-deriving from DailyUsage, which only ever holds *today*.
struct DayRecord: Codable {
    var count: Int
    var overridesUsed: Int
    var baseLimit: Int
    var bySite: [String: Int] = [:]
    // True for days inside the baseline-measurement week (limits off). Excluded from streaks,
    // water-saved math, and the calendar; only used to compute the baseline average.
    var measuring: Bool = false

    enum CodingKeys: String, CodingKey {
        case count, overridesUsed, baseLimit, bySite, measuring
    }

    init(count: Int, overridesUsed: Int, baseLimit: Int, bySite: [String: Int] = [:], measuring: Bool = false) {
        self.count = count
        self.overridesUsed = overridesUsed
        self.baseLimit = baseLimit
        self.bySite = bySite
        self.measuring = measuring
    }

    // Tolerant decode: fields added after the first release use decodeIfPresent so previously
    // saved history isn't discarded.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        count = try container.decode(Int.self, forKey: .count)
        overridesUsed = try container.decode(Int.self, forKey: .overridesUsed)
        baseLimit = try container.decode(Int.self, forKey: .baseLimit)
        bySite = try container.decodeIfPresent([String: Int].self, forKey: .bySite) ?? [:]
        measuring = try container.decodeIfPresent(Bool.self, forKey: .measuring) ?? false
    }
}
