import Foundation

// Which passages the person has finished, kept on the phone. Deliberately local: it's cheap to
// rebuild, and it's what lets the library offer something new instead of repeating itself.
@MainActor
final class ReadingProgress: ObservableObject {
    @Published private(set) var completed: Set<String>

    private let defaults: UserDefaults
    private static let key = "odin.reading.completed"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        completed = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func isCompleted(_ id: String) -> Bool { completed.contains(id) }

    func markCompleted(_ id: String) {
        guard completed.insert(id).inserted else { return }
        defaults.set(Array(completed).sorted(), forKey: Self.key)
    }

    /// Unfinished passages first, easiest to hardest, then the finished ones in the same order, so
    /// the top of the list is always the natural next thing to read.
    nonisolated static func ordered(_ passages: [ReadingContent], completed: Set<String>) -> [ReadingContent] {
        func rank(_ a: ReadingContent, _ b: ReadingContent) -> Bool {
            (a.difficulty, a.id) < (b.difficulty, b.id)
        }
        let unread = passages.filter { !completed.contains($0.id) }.sorted(by: rank)
        let finished = passages.filter { completed.contains($0.id) }.sorted(by: rank)
        return unread + finished
    }
}
