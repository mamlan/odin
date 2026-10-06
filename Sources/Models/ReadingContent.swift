import Foundation

// Reading passages as published by the content pipeline (content/tools/build.py) and downloaded by
// ContentService. Every field except the ones marked optional is always present in a pack; unknown
// fields from a newer pack are ignored, so adding fields later doesn't break older app versions.

struct ContentSource: Codable, Hashable {
    /// "original", "wikipedia" or "public_domain".
    let kind: String
    let title: String
    let author: String?
    let url: String?
    let license: String
    let publicationYear: Int?
    let revisionId: Int?
    let retrieved: String?

    var isOriginal: Bool { kind == "original" }

    /// What must be shown to readers: CC BY-SA requires crediting the source, and it's the right
    /// thing to do for public-domain works too. Original passages need no credit.
    var creditLine: String? {
        guard !isOriginal else { return nil }
        var parts = [title]
        if let author { parts.append(author) }
        if let publicationYear { parts.append(String(publicationYear)) }
        parts.append(license)
        return parts.joined(separator: " \u{00B7} ")
    }

    var linkURL: URL? { url.flatMap(URL.init(string:)) }
}

struct ReadingQuestion: Codable, Identifiable, Hashable {
    let id: String
    let skill: String
    let prompt: String
    let choices: [String]
    let correctIndex: Int
    let explanation: String
}

struct ReadingContent: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let topic: String
    /// 1 (easiest) to 5.
    let difficulty: Int
    let readingGrade: Double
    let wordCount: Int
    let text: String
    let source: ContentSource
    let questions: [ReadingQuestion]

    var topicLabel: String { topic.prefix(1).uppercased() + topic.dropFirst() }
}

// MARK: - Pack and manifest (the wire format)

struct ContentPack<Item: Codable>: Codable {
    let schemaVersion: Int
    let type: String
    let items: [Item]
}

struct ContentManifest: Codable {
    struct PackInfo: Codable, Equatable {
        let id: String
        let type: String
        let path: String
        let sha256: String
        let bytes: Int
        let itemCount: Int
    }

    let schemaVersion: Int
    let generatedAt: String?
    let packs: [PackInfo]
}
