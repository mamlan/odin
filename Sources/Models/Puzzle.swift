import Foundation

struct Puzzle: Codable, Identifiable, Hashable {
    let id: Int
    let prompt: String
    let answer: String
    let hint: String
    // Other phrasings that are equally right ("picture" for "photo", "a nickel" for "5 cents").
    // Matching ignores case, punctuation, articles, plurals and number-words, so these only need
    // to cover genuinely different words.
    var aliases: [String] = []
}
