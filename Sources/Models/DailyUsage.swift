import Foundation

// Mirrors the Chrome extension's lib/storage.js usage shape (day-keyed count/bySite/overrides)
// so the two clients reason about "a day of usage" identically, even though they don't yet share
// a backend to actually sync between them.
struct DailyUsage: Codable {
    var day: String
    var count: Int
    var bySite: [String: Int]
    var overrides: Int

    static func empty(day: String) -> DailyUsage {
        DailyUsage(day: day, count: 0, bySite: [:], overrides: 0)
    }
}
