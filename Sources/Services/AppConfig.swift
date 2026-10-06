import Foundation

// Build-time values injected through Config/Secrets.xcconfig -> Info.plist. Anything unset reads as
// nil so the matching feature (analytics, a support link) is simply absent rather than broken.
enum AppConfig {
    private static func string(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static var postHogProjectToken: String? { string("PostHogProjectToken") }
    static var postHogHost: String? { string("PostHogHost") }
    static var supportEmail: String? { string("SupportEmail") }
    /// Where the practice-content packs are hosted (see content/README.md). Unset = bundled set only.
    static var contentBaseURL: URL? {
        guard var value = string("ContentBaseURL") else { return nil }
        if !value.hasSuffix("/") { value += "/" }
        return URL(string: value)
    }
    static var privacyPolicyURL: URL? { string("PrivacyPolicyURL").flatMap(URL.init(string:)) }
    static var termsURL: URL? { string("TermsURL").flatMap(URL.init(string:)) }

    static var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }
}
