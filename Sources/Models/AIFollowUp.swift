import Foundation

// Closes the loop on a visit to an AI app: what the person guessed before going, kept until they
// come back and say whether the guess was right and what they learned.
struct AIFollowUp: Codable, Identifiable, Equatable {
    enum Verdict: String, CaseIterable, Identifiable {
        case right = "Yes, I was right"
        case partly = "Partly"
        case wrong = "No, I was off"
        case unsure = "I still can\u{2019}t tell"

        var id: String { rawValue }
    }

    /// What the guide knows when the person chooses to continue to the app.
    struct Draft: Equatable {
        let task: String
        let breadcrumb: String
        let guess: String
        let need: AINeed
    }

    /// Questions older than this are dropped: the visit is no longer fresh enough to learn from.
    static let lifetime: TimeInterval = 48 * 60 * 60

    let id: UUID
    /// When the AI apps close again, which is when the question is asked.
    let dueAt: Date
    let task: String
    let breadcrumb: String
    let guess: String
    let need: AINeed

    init(id: UUID = UUID(), dueAt: Date, draft: Draft) {
        self.id = id
        self.dueAt = dueAt
        task = draft.task
        breadcrumb = draft.breadcrumb
        guess = draft.guess
        need = draft.need
    }

    func isDue(at now: Date) -> Bool { now >= dueAt && !isExpired(at: now) }

    func isExpired(at now: Date) -> Bool { now.timeIntervalSince(dueAt) > Self.lifetime }

    var journalTitle: String { "What I learned: \(task)" }

    /// The finished loop as a journal entry, so it can be reread and comes back in Quick recall.
    func journalBody(verdict: Verdict, learned: String) -> String {
        """
        \(breadcrumb)

        My guess: \(guess)
        Was it right? \(verdict.rawValue)

        What I learned: \(learned.trimmingCharacters(in: .whitespacesAndNewlines))
        """
    }
}
