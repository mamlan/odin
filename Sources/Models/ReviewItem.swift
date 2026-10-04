import Foundation

// A past journal entry or manual-solve log resurfaced for retrieval practice — Dunlosky et al.
// (2013) and the 2021 meta-analysis of 242 studies both rank retrieval practice as the single
// highest-utility learning technique studied, well above rereading. `answer` is the user's own
// past words, revealed only after they attempt to recall it themselves.
struct ReviewItem: Identifiable {
    let id: String
    let date: Date
    let prompt: String
    let category: ActivityCategory?
    let answer: String
}
