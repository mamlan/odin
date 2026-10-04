import Foundation

// Procedural item generation for the two domains that lend themselves to it — quantitative
// (number series) and spatial (pattern sequences, see PatternTile). This is what makes
// continuous re-testing honest: a fresh item every time, not a fixed bank the user memorizes
// after the first attempt. Uses a seeded generator (SystemRandomNumberGenerator wrapped with a
// seed) so a given seed always produces the same item — useful for previews/tests — but callers
// normally pass a fresh seed per session.
enum AssessmentItemGenerator {
    // MARK: Quantitative — number series

    static func quantitativeItem(seed: Int) -> AssessmentItem {
        var rng = SeededGenerator(seed: seed)
        let ruleKind = Int.random(in: 0...2, using: &rng)
        let start = Int.random(in: 1...9, using: &rng)
        let step = Int.random(in: 2...6, using: &rng)

        var sequence: [Int] = []
        let correctValue: Int
        var promptSuffix = ""

        switch ruleKind {
        case 0: // arithmetic: +step each time
            sequence = (0..<4).map { start + $0 * step }
            correctValue = start + 4 * step
            promptSuffix = "each number increases by the same amount"
        case 1: // geometric: *step each time (kept small so numbers don't explode)
            let ratio = Int.random(in: 2...3, using: &rng)
            sequence = (0..<4).map { start * Int(pow(Double(ratio), Double($0))) }
            correctValue = start * Int(pow(Double(ratio), 4))
            promptSuffix = "each number follows a multiplying pattern"
        default: // alternating add: +step, +step*2, +step, +step*2, ...
            var values = [start]
            for i in 0..<4 {
                values.append(values.last! + (i % 2 == 0 ? step : step * 2))
            }
            sequence = Array(values.prefix(4))
            correctValue = values[4]
            promptSuffix = "the amount added alternates"
        }

        let distractors = Set([
            correctValue + step,
            correctValue - step,
            correctValue + 1,
        ]).filter { $0 != correctValue }
        var choices = ([correctValue] + Array(distractors.prefix(3))).map { String($0) }
        while choices.count < 4 { choices.append(String(correctValue + choices.count * 3)) }

        let (shuffled, correctIndex) = shuffle(choices: choices, correctIndex: 0, seed: seed)

        return AssessmentItem(
            id: "quant-\(seed)",
            domain: .quantitative,
            prompt: "What number comes next: \(sequence.map(String.init).joined(separator: ", ")), ?\n(\(promptSuffix))",
            passage: nil,
            sequence: [],
            textChoices: shuffled,
            shapeChoices: [],
            correctIndex: correctIndex
        )
    }

    // MARK: Spatial — pattern sequences

    static func spatialItem(seed: Int) -> AssessmentItem {
        var rng = SeededGenerator(seed: seed)
        let ruleKind = Int.random(in: 0...2, using: &rng)
        let shapes = ShapeKind.allCases

        var sequence: [PatternTile] = []
        var correctTile: PatternTile
        var distractorTiles: [PatternTile]

        switch ruleKind {
        case 0: // fill/outline alternation, fixed shape
            let shape = shapes.randomElement(using: &rng) ?? .circle
            sequence = (0..<4).map { PatternTile.single(shape: shape, filled: $0 % 2 == 0) }
            correctTile = .single(shape: shape, filled: 4 % 2 == 0)
            distractorTiles = [
                .single(shape: shape, filled: 4 % 2 != 0),
                .single(shape: shapes.first { $0 != shape } ?? .square, filled: 4 % 2 == 0),
                .single(shape: shapes.last { $0 != shape } ?? .triangle, filled: 4 % 2 != 0),
            ]
        case 1: // shape-identity cycling through 3 shapes
            let cycle = Array(shapes.shuffled(using: &rng).prefix(3))
            sequence = (0..<4).map { PatternTile.single(shape: cycle[$0 % 3], filled: true) }
            correctTile = .single(shape: cycle[4 % 3], filled: true)
            distractorTiles = cycle.filter { $0 != cycle[4 % 3] }.map { PatternTile.single(shape: $0, filled: true) }
                + [.single(shape: shapes.first { !cycle.contains($0) } ?? .star, filled: true)]
        default: // count progression, fixed shape
            let shape = shapes.randomElement(using: &rng) ?? .star
            let startCount = Int.random(in: 1...2, using: &rng)
            sequence = (0..<4).map { PatternTile.repeated(shape: shape, count: startCount + $0) }
            let nextCount = startCount + 4
            correctTile = .repeated(shape: shape, count: nextCount)
            distractorTiles = [
                .repeated(shape: shape, count: max(1, nextCount - 1)),
                .repeated(shape: shape, count: nextCount + 1),
                .repeated(shape: shape, count: max(1, nextCount - 2)),
            ]
        }

        var choiceTiles = [correctTile] + distractorTiles
        choiceTiles = Array(choiceTiles.prefix(4))
        while choiceTiles.count < 4 { choiceTiles.append(.blank) }

        let correctIndex = choiceTiles.firstIndex(of: correctTile) ?? 0
        let (shuffledTiles, shuffledCorrectIndex) = shuffleShapes(choices: choiceTiles, correctIndex: correctIndex, seed: seed)

        return AssessmentItem(
            id: "spatial-\(seed)",
            domain: .spatial,
            prompt: "What comes next in the pattern?",
            passage: nil,
            sequence: sequence,
            textChoices: [],
            shapeChoices: shuffledTiles,
            correctIndex: shuffledCorrectIndex
        )
    }

    // MARK: Shuffling helpers — keeps the correct answer from always landing in the same slot

    static func shuffle(choices: [String], correctIndex: Int, seed: Int) -> (choices: [String], correctIndex: Int) {
        var rng = SeededGenerator(seed: seed &+ 1000)
        let correctValue = choices[correctIndex]
        let shuffled = choices.shuffled(using: &rng)
        return (shuffled, shuffled.firstIndex(of: correctValue) ?? 0)
    }

    private static func shuffleShapes(choices: [PatternTile], correctIndex: Int, seed: Int) -> (choices: [PatternTile], correctIndex: Int) {
        var rng = SeededGenerator(seed: seed &+ 2000)
        let correctValue = choices[correctIndex]
        let indices = Array(choices.indices).shuffled(using: &rng)
        let shuffled = indices.map { choices[$0] }
        return (shuffled, shuffled.firstIndex(of: correctValue) ?? 0)
    }
}

// A tiny deterministic RNG so a given seed always reproduces the same item — Swift's
// SystemRandomNumberGenerator has no seeding API, so `Int.random(using:)` needs a custom one.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(bitPattern: Int64(seed)) &+ 0x9E3779B97F4A7C15
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
