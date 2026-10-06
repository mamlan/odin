import Foundation

// New sessions are all `.timer`. `.thinkFirst` is what sessions were tagged before Think First and
// the Focus Timer became one flow; old saved sessions and history still carry it, and the app
// treats it exactly like `.timer` (it must stay decodable, so it isn't removed).
enum FocusSessionKind: String, Codable {
    case thinkFirst
    case timer
}
