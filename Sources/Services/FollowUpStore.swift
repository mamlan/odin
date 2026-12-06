import Foundation

// The follow-up questions still waiting for an answer (see AIFollowUp). Kept on this device only:
// they last two days at most, and what the person writes in reply is saved to the journal.
@MainActor
final class FollowUpStore: ObservableObject {
    /// A few, so a second visit doesn't silently erase the first one's question, without letting a
    /// backlog build up.
    static let capacity = 3

    @Published private(set) var pending: [AIFollowUp] = []
    /// The oldest question ready to be asked, as of the last `refresh`.
    @Published private(set) var due: AIFollowUp?

    private let defaults: UserDefaults
    private static let pendingKey = "rethink.aiFollowUps"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.pendingKey),
           let decoded = try? JSONDecoder().decode([AIFollowUp].self, from: data) {
            pending = decoded
        }
    }

    func add(_ followUp: AIFollowUp, now: Date = Date()) {
        pending.append(followUp)
        pending = Array(pending.suffix(Self.capacity))
        refresh(now: now)
    }

    /// Answered or skipped — either way it isn't asked again.
    func remove(_ id: UUID, now: Date = Date()) {
        pending.removeAll { $0.id == id }
        refresh(now: now)
    }

    /// Time passing is what makes a question due, so call this whenever a screen that shows it
    /// appears or the app returns to the foreground.
    func refresh(now: Date = Date()) {
        pending.removeAll { $0.isExpired(at: now) }
        due = pending.filter { $0.isDue(at: now) }.min { $0.dueAt < $1.dueAt }
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(pending) else { return }
        defaults.set(data, forKey: Self.pendingKey)
    }
}
