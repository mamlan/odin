import Foundation

// green = stayed at or under that day's limit. yellow = went over but covered it with an
// override. red = went over with no override used. noData = before the app was tracking, or a
// future day.
enum DayStatus {
    case underLimit
    case overWithOverride
    case overLimit
    case noData

    init(record: DayRecord?) {
        guard let record, !record.measuring else {
            self = .noData
            return
        }
        if record.count <= record.baseLimit {
            self = .underLimit
        } else if record.overridesUsed > 0 {
            self = .overWithOverride
        } else {
            self = .overLimit
        }
    }
}
