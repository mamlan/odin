import Foundation

// Which of the Focus hub's session-starting cards a session came from — Think First (reason
// required up front) and Focus Timer (plain duration, no reason) both run through the same
// FocusSessionStore/FocusSession machinery, just with different entry requirements.
enum FocusSessionKind: String, Codable {
    case thinkFirst
    case timer
}
