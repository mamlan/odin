import Foundation

// Shared between the main app target and the Monitor extension target (both list this file
// explicitly in project.yml) — the App Group container is the only way two separate processes
// can see the same UserDefaults.
enum AppGroup {
    static let identifier = "group.com.mishkatamlan.rethinkapp.shared"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }
}
