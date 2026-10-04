import Foundation

// One place that decides whether a typed answer matches a puzzle, shared by the Daily Challenge and
// Logic Games. Forgiving about phrasing (case, punctuation, "a/an/the", plurals, "nine" vs "9",
// extra words like "it's a hole") but not about meaning: the answer — or one of the puzzle's
// aliases — has to appear in what was typed, whole words only, with only a few extra words around it.
enum PuzzleAnswerMatcher {
    /// How many extra words may surround the answer ("I think it might be the …").
    private static let maximumFillerWords = 4

    static func isCorrect(_ input: String, for puzzle: Puzzle) -> Bool {
        let given = tokens(input)
        guard !given.isEmpty else { return false }
        let givenJoined = given.joined()

        for candidate in [puzzle.answer] + puzzle.aliases {
            let wanted = tokens(candidate)
            guard !wanted.isEmpty else { continue }
            // "tea pot" vs "teapot"
            if given == wanted || givenJoined == wanted.joined() { return true }
            if given.count <= wanted.count + maximumFillerWords, containsRun(of: wanted, in: given) { return true }
        }
        return false
    }

    // MARK: Normalization

    private static let articles: Set<String> = ["a", "an", "the"]

    private static let numberWords: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13,
        "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18,
        "nineteen": 19, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60,
        "seventy": 70, "eighty": 80, "ninety": 90,
    ]

    static func tokens(_ text: String) -> [String] {
        let lowered = text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        let characters = Array(lowered.filter { $0 != "'" })

        // Keep letters and digits; keep "." and "/" only inside numbers (7.5, 1/2); everything else
        // separates words.
        var cleaned = ""
        for (index, character) in characters.enumerated() {
            if character.isLetter || character.isNumber {
                cleaned.append(character)
            } else if character == "." || character == "/",
                      index > 0, index + 1 < characters.count,
                      characters[index - 1].isNumber, characters[index + 1].isNumber {
                cleaned.append(character)
            } else {
                cleaned.append(" ")
            }
        }

        var result: [String] = []
        for word in cleaned.split(separator: " ").map(String.init) where !articles.contains(word) {
            let value = numberWords[word].map(String.init) ?? stem(word)
            // "twenty five" -> "25"
            if let last = result.last, let tens = Int(last), tens >= 20, tens % 10 == 0,
               let ones = Int(value), ones < 10, value.count == 1 {
                result[result.count - 1] = String(tens + ones)
            } else {
                result.append(value)
            }
        }
        return result
    }

    // Light plural handling so "eggs"/"egg" and "roosters"/"rooster" agree. Applied to both the
    // typed answer and the expected one, so it only needs to be consistent, not linguistically perfect.
    private static func stem(_ word: String) -> String {
        guard word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") else { return word }
        return String(word.dropLast())
    }

    private static func containsRun(of wanted: [String], in given: [String]) -> Bool {
        guard wanted.count <= given.count else { return false }
        for start in 0...(given.count - wanted.count) where Array(given[start..<(start + wanted.count)]) == wanted {
            return true
        }
        return false
    }
}
