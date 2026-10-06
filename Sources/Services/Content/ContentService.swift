import Combine
import CryptoKit
import Foundation

// Keeps the app's practice content (reading passages so far) out of the app binary. The content
// lives as static, versioned JSON files on a CDN (see content/README.md); this service downloads
// what's needed, verifies it, and caches it on the phone.
//
// What the app shows, in order of preference:
//   1. the last pack that downloaded and verified (the cache), else
//   2. a small starter set bundled with the app, so a first launch — or one with no connection —
//      still has something to offer.
// Failures are silent by design: being offline is normal, and the app just keeps using what it has.
//
// Safety: a pack replaces the cache only if its SHA-256 matches the manifest, it decodes, its
// schema version is one this build understands, and it isn't empty — so a corrupted or truncated
// download can never wipe out good content.
@MainActor
final class ContentService: ObservableObject {
    /// The newest pack format this build can read. A pack with a higher number is ignored (the
    /// person needs an app update) rather than half-understood.
    nonisolated static let supportedSchemaVersion = 1
    nonisolated static let readingPackID = "reading"

    @Published private(set) var reading: [ReadingContent]
    @Published private(set) var isRefreshing = false

    private let baseURL: URL?
    private let session: URLSession
    private let cacheDirectory: URL?
    private let defaults: UserDefaults
    private let now: () -> Date

    private static let lastCheckKey = "odin.content.lastCheck"
    private static let lastAttemptKey = "odin.content.lastAttempt"
    private static let cachedHashKey = "odin.content.reading.sha256"

    /// How long a successful check is trusted, and how soon a failed one may be retried.
    static let checkInterval: TimeInterval = 6 * 3600
    static let retryInterval: TimeInterval = 15 * 60

    init(
        baseURL: URL?,
        session: URLSession = .shared,
        cacheDirectory: URL?,
        bundledSeed: Data?,
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.baseURL = baseURL
        self.session = session
        self.cacheDirectory = cacheDirectory
        self.defaults = defaults
        self.now = now

        let seed = bundledSeed.flatMap { Self.decodePack($0) } ?? []
        if let cached = Self.readCache(in: cacheDirectory, defaults: defaults) {
            reading = cached
        } else {
            reading = seed
        }
    }

    // MARK: Refresh

    /// Checks for new content at most every few hours. Safe to call on every launch and foreground.
    func refreshIfNeeded() async {
        await refresh(force: false)
    }

    func refresh(force: Bool) async {
        guard let baseURL, !isRefreshing else { return }
        let current = now()
        if !force {
            if let last = defaults.object(forKey: Self.lastCheckKey) as? Date, current.timeIntervalSince(last) < Self.checkInterval { return }
            if let attempt = defaults.object(forKey: Self.lastAttemptKey) as? Date, current.timeIntervalSince(attempt) < Self.retryInterval { return }
        }
        isRefreshing = true
        defer { isRefreshing = false }
        defaults.set(current, forKey: Self.lastAttemptKey)

        do {
            let manifestData = try await fetch(baseURL.appendingPathComponent("manifest.json"))
            let manifest = try JSONDecoder().decode(ContentManifest.self, from: manifestData)
            guard manifest.schemaVersion <= Self.supportedSchemaVersion,
                  let info = manifest.packs.first(where: { $0.id == Self.readingPackID }),
                  Self.isSafeRelativePath(info.path) else {
                defaults.set(current, forKey: Self.lastCheckKey)
                return
            }

            // Unchanged since last time: nothing to download.
            if defaults.string(forKey: Self.cachedHashKey) == info.sha256, Self.readCache(in: cacheDirectory, defaults: defaults) != nil {
                defaults.set(current, forKey: Self.lastCheckKey)
                return
            }

            let packData = try await fetch(baseURL.appendingPathComponent(info.path))
            guard Self.sha256Hex(packData) == info.sha256,
                  let items = Self.decodePack(packData), !items.isEmpty else { return }

            Self.writeCache(packData, hash: info.sha256, to: cacheDirectory, defaults: defaults)
            reading = items
            defaults.set(current, forKey: Self.lastCheckKey)
        } catch {
            // Offline, a bad response, a timeout: keep using what we have; try again later.
        }
    }

    // MARK: Pure helpers (also used by tests)

    nonisolated static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    nonisolated static func decodePack(_ data: Data) -> [ReadingContent]? {
        guard let pack = try? JSONDecoder().decode(ContentPack<ReadingContent>.self, from: data),
              pack.schemaVersion <= supportedSchemaVersion, pack.type == "reading" else { return nil }
        // Drop anything malformed rather than crash on it later (a correctIndex out of range, say).
        return pack.items.filter { item in
            !item.questions.isEmpty && item.questions.allSatisfy {
                $0.choices.count >= 2 && $0.choices.indices.contains($0.correctIndex)
            }
        }
    }

    /// The manifest is trusted only as far as the CDN it came from, but a path should still never
    /// be able to escape the content folder or point at another host.
    nonisolated static func isSafeRelativePath(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.contains("..") && !path.contains("://")
    }

    // MARK: Network and cache

    private func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func cacheFile(in directory: URL?) -> URL? {
        directory?.appendingPathComponent("reading.json")
    }

    private static func readCache(in directory: URL?, defaults: UserDefaults) -> [ReadingContent]? {
        guard let file = cacheFile(in: directory), let data = try? Data(contentsOf: file) else { return nil }
        // A cache that no longer matches the hash we recorded was damaged or edited; don't trust it.
        guard defaults.string(forKey: cachedHashKey) == sha256Hex(data) else { return nil }
        guard let items = decodePack(data), !items.isEmpty else { return nil }
        return items
    }

    private static func writeCache(_ data: Data, hash: String, to directory: URL?, defaults: UserDefaults) {
        guard var file = cacheFile(in: directory), let directory else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard (try? data.write(to: file, options: .atomic)) != nil else { return }
        // Re-downloadable, so it doesn't belong in the person's iCloud backup.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? file.setResourceValues(values)
        defaults.set(hash, forKey: cachedHashKey)
    }
}
