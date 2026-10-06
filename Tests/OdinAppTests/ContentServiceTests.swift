import XCTest
@testable import OdinApp

// Serves canned responses in place of the network, and counts the requests made.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var responses: [String: (status: Int, data: Data)] = [:]
    nonisolated(unsafe) static var requested: [String] = []
    nonisolated(unsafe) static var failAll = false

    static func reset() { responses = [:]; requested = []; failAll = false }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let path = request.url?.path ?? ""
        Self.requested.append(path)
        if Self.failAll {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let stub = Self.responses[path] ?? (404, Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: stub.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: stub.data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
final class ContentServiceTests: XCTestCase {
    private var cacheDir: URL!
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var clock = Date(timeIntervalSince1970: 1_000_000)
    private let base = URL(string: "https://content.example.com/odin/")!

    override func setUp() {
        super.setUp()
        StubURLProtocol.reset()
        suiteName = "odin.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("odin-content-\(UUID().uuidString)")
        clock = Date(timeIntervalSince1970: 1_000_000)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: cacheDir)
        super.tearDown()
    }

    // MARK: Fixtures

    private func item(_ id: String, difficulty: Int = 2, correctIndex: Int = 1) -> ReadingContent {
        ReadingContent(
            id: id, title: "Title \(id)", topic: "science", difficulty: difficulty, readingGrade: 7.5, wordCount: 120,
            text: "Some passage text.",
            source: ContentSource(kind: "original", title: "Title \(id)", author: "Odin", url: nil, license: "Original", publicationYear: nil, revisionId: nil, retrieved: nil),
            questions: [ReadingQuestion(id: "\(id)-q1", skill: "inference", prompt: "What follows from this?", choices: ["a", "b", "c", "d"], correctIndex: correctIndex, explanation: "Because the passage says so.")]
        )
    }

    private func packData(_ items: [ReadingContent], schema: Int = 1) -> Data {
        try! JSONEncoder().encode(ContentPack(schemaVersion: schema, type: "reading", items: items))
    }

    private func manifestData(for pack: Data, path: String = "packs/reading.json", schema: Int = 1, hash: String? = nil, items: Int = 1) -> Data {
        let info = ContentManifest.PackInfo(id: "reading", type: "reading", path: path, sha256: hash ?? ContentService.sha256Hex(pack), bytes: pack.count, itemCount: items)
        return try! JSONEncoder().encode(ContentManifest(schemaVersion: schema, generatedAt: nil, packs: [info]))
    }

    private func serve(_ items: [ReadingContent], schema: Int = 1, hash: String? = nil, path: String = "packs/reading.json") -> Data {
        let pack = packData(items, schema: schema)
        StubURLProtocol.responses["/odin/manifest.json"] = (200, manifestData(for: pack, path: path, hash: hash, items: items.count))
        StubURLProtocol.responses["/odin/\(path)"] = (200, pack)
        return pack
    }

    private func makeService(baseURL: URL? = nil, seed: [ReadingContent]? = nil) -> ContentService {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return ContentService(
            baseURL: baseURL ?? base,
            session: URLSession(configuration: config),
            cacheDirectory: cacheDir,
            bundledSeed: seed.map { packData($0) },
            defaults: defaults,
            now: { [unowned self] in self.clock }
        )
    }

    // MARK: Tests

    func testStartsWithTheBundledSeedWhenNothingIsCached() {
        let service = makeService(seed: [item("seed-1"), item("seed-2")])
        XCTAssertEqual(service.reading.map(\.id), ["seed-1", "seed-2"])
    }

    func testRefreshDownloadsVerifiesAndPublishes() async {
        _ = serve([item("rd-001"), item("rd-002"), item("rd-003")])
        let service = makeService(seed: [item("seed-1")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["rd-001", "rd-002", "rd-003"])
    }

    func testDownloadedContentSurvivesRelaunchWithoutTheNetwork() async {
        _ = serve([item("rd-001"), item("rd-002")])
        await makeService(seed: [item("seed-1")]).refresh(force: true)

        StubURLProtocol.failAll = true
        let relaunched = makeService(seed: [item("seed-1")])
        XCTAssertEqual(relaunched.reading.map(\.id), ["rd-001", "rd-002"], "reads the cache, not the seed")
    }

    func testACorruptedDownloadIsRejectedAndKeepsWhatWeHave() async {
        _ = serve([item("rd-001")], hash: String(repeating: "0", count: 64))
        let service = makeService(seed: [item("seed-1")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["seed-1"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: cacheDir.appendingPathComponent("reading.json").path), "nothing cached")
    }

    func testAPackFromANewerSchemaIsIgnored() async {
        let pack = packData([item("rd-001")], schema: 99)
        StubURLProtocol.responses["/odin/manifest.json"] = (200, manifestData(for: pack, schema: 99))
        StubURLProtocol.responses["/odin/packs/reading.json"] = (200, pack)
        let service = makeService(seed: [item("seed-1")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["seed-1"])
        XCTAssertFalse(StubURLProtocol.requested.contains("/odin/packs/reading.json"), "doesn't even download it")
    }

    func testAnEmptyPackNeverReplacesGoodContent() async {
        _ = serve([])
        let service = makeService(seed: [item("seed-1")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["seed-1"])
    }

    func testOfflineKeepsContentAndDoesNotCrash() async {
        StubURLProtocol.failAll = true
        let service = makeService(seed: [item("seed-1")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["seed-1"])
        XCTAssertFalse(service.isRefreshing)
    }

    func testAFailedCheckIsNotRetriedImmediately() async {
        StubURLProtocol.failAll = true
        let service = makeService(seed: [item("seed-1")])
        await service.refreshIfNeeded()
        let first = StubURLProtocol.requested.count
        XCTAssertEqual(first, 1)

        clock = clock.addingTimeInterval(60)
        await service.refreshIfNeeded()
        XCTAssertEqual(StubURLProtocol.requested.count, first, "a minute later: no new request")

        clock = clock.addingTimeInterval(ContentService.retryInterval)
        await service.refreshIfNeeded()
        XCTAssertGreaterThan(StubURLProtocol.requested.count, first, "after the retry interval: tries again")
    }

    func testASuccessfulCheckIsTrustedForHours() async {
        _ = serve([item("rd-001")])
        let service = makeService()
        await service.refreshIfNeeded()
        let requests = StubURLProtocol.requested.count

        clock = clock.addingTimeInterval(3600)
        await service.refreshIfNeeded()
        XCTAssertEqual(StubURLProtocol.requested.count, requests, "an hour later: nothing to do")

        clock = clock.addingTimeInterval(ContentService.checkInterval)
        await service.refreshIfNeeded()
        XCTAssertGreaterThan(StubURLProtocol.requested.count, requests)
    }

    func testUnchangedContentCostsOnlyTheManifest() async {
        _ = serve([item("rd-001")])
        let service = makeService()
        await service.refresh(force: true)
        StubURLProtocol.requested = []

        await service.refresh(force: true)
        XCTAssertEqual(StubURLProtocol.requested, ["/odin/manifest.json"], "no pack download when the hash is unchanged")
    }

    func testNewContentReplacesTheOldPack() async {
        _ = serve([item("rd-001")])
        let service = makeService()
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["rd-001"])

        _ = serve([item("rd-001"), item("rd-002")])
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["rd-001", "rd-002"])
    }

    func testATamperedCacheIsNotTrusted() async {
        _ = serve([item("rd-001"), item("rd-002")])
        await makeService(seed: [item("seed-1")]).refresh(force: true)

        let file = cacheDir.appendingPathComponent("reading.json")
        try! Data("{\"schemaVersion\":1,\"type\":\"reading\",\"items\":[]}".utf8).write(to: file)

        let relaunched = makeService(seed: [item("seed-1")])
        XCTAssertEqual(relaunched.reading.map(\.id), ["seed-1"], "falls back to the seed")
    }

    func testMalformedItemsAreDroppedNotCrashedOn() {
        let good = item("good")
        let outOfRange = item("bad", correctIndex: 9)
        let decoded = ContentService.decodePack(packData([good, outOfRange]))
        XCTAssertEqual(decoded?.map(\.id), ["good"])
    }

    func testUnsafePathsInAManifestAreRefused() {
        XCTAssertTrue(ContentService.isSafeRelativePath("packs/reading.json"))
        XCTAssertFalse(ContentService.isSafeRelativePath("../etc/passwd"))
        XCTAssertFalse(ContentService.isSafeRelativePath("/packs/reading.json"))
        XCTAssertFalse(ContentService.isSafeRelativePath("https://evil.example.com/reading.json"))
        XCTAssertFalse(ContentService.isSafeRelativePath(""))
    }

    func testNoBaseURLMeansBundledOnlyAndNoRequests() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        let service = ContentService(baseURL: nil, session: URLSession(configuration: config), cacheDirectory: cacheDir,
                                     bundledSeed: packData([item("seed-1")]), defaults: defaults)
        await service.refresh(force: true)
        XCTAssertEqual(service.reading.map(\.id), ["seed-1"])
        XCTAssertTrue(StubURLProtocol.requested.isEmpty)
    }

    func testShaMatchesAKnownValue() {
        XCTAssertEqual(ContentService.sha256Hex(Data("abc".utf8)), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}

@MainActor
final class ReadingProgressTests: XCTestCase {
    private func passage(_ id: String, _ difficulty: Int) -> ReadingContent {
        ReadingContent(id: id, title: id, topic: "history", difficulty: difficulty, readingGrade: 8, wordCount: 120, text: "x",
                       source: ContentSource(kind: "original", title: id, author: nil, url: nil, license: "Original", publicationYear: nil, revisionId: nil, retrieved: nil),
                       questions: [])
    }

    func testUnreadComesFirstEasiestToHardest() {
        let all = [passage("c", 3), passage("a", 1), passage("b", 1), passage("d", 5)]
        let ordered = ReadingProgress.ordered(all, completed: ["a"])
        XCTAssertEqual(ordered.map(\.id), ["b", "c", "d", "a"])
    }

    func testCompletionPersists() {
        let suite = "odin.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = ReadingProgress(defaults: defaults)
        XCTAssertFalse(progress.isCompleted("rd-001"))
        progress.markCompleted("rd-001")
        progress.markCompleted("rd-001")
        XCTAssertTrue(ReadingProgress(defaults: defaults).isCompleted("rd-001"), "a new instance reads it back")
        XCTAssertEqual(defaults.stringArray(forKey: "odin.reading.completed"), ["rd-001"])
    }

    func testTopicLabelIsCapitalized() {
        XCTAssertEqual(passage("x", 1).topicLabel, "History")
    }
}
