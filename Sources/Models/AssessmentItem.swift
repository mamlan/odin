import Foundation

// Not Codable — see PatternTile's note. Every item is either text-choice (verbal, quantitative,
// reading, problem solving) or shape-choice (spatial); the unused half of the pair is just empty,
// which keeps this one flat struct instead of a protocol/associated-type hierarchy for two
// variants that share almost everything (domain, prompt, correctIndex, grading).
struct AssessmentItem: Identifiable {
    let id: String
    let domain: AssessmentDomain
    let prompt: String
    let passage: String?
    let sequence: [PatternTile]
    let textChoices: [String]
    let shapeChoices: [PatternTile]
    let correctIndex: Int

    var isShapeBased: Bool { domain == .spatial }
}
