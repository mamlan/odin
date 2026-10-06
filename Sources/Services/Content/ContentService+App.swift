import Foundation

extension ContentService {
    /// The app's real configuration: the CDN from Config/Secrets.xcconfig (none = bundled starter
    /// set only), the starter set from the app bundle, and a cache in Application Support.
    convenience init() {
        let seed = Bundle.main.url(forResource: "reading-seed", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        self.init(
            baseURL: AppConfig.contentBaseURL,
            cacheDirectory: support?.appendingPathComponent("OdinContent", isDirectory: true),
            bundledSeed: seed
        )
    }
}
