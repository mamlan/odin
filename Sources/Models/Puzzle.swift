import Foundation

struct Puzzle: Codable, Identifiable, Hashable {
    let id: Int
    let prompt: String
    let answer: String
    let hint: String
}
