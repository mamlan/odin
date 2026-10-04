import Foundation

// The visual vocabulary for Spatial Reasoning items — deliberately simpler than true Raven's-style
// matrix completion (a 3x3 grid with generated distractor tiles is a much larger visual-generation
// problem). Two robust, unambiguous rule shapes instead: a fill/outline or shape-identity cycle,
// and a repeated-count progression. Both render reliably with plain SF Symbols and avoid rotation-
// symmetry pitfalls (a rotated circle or square looks identical to itself, which would make a
// rotation-based rule invisible/unfair — so rotation isn't used as a rule here at all).
//
// Not Codable — items are generated fresh every session (procedurally for this domain), never
// persisted; only AssessmentResult (the score) is saved.
enum ShapeKind: String, CaseIterable {
    case circle, square, triangle, star

    var symbolName: String {
        switch self {
        case .circle: return "circle"
        case .square: return "square"
        case .triangle: return "triangle"
        case .star: return "star"
        }
    }
}

enum PatternTile: Equatable {
    case single(shape: ShapeKind, filled: Bool)
    case repeated(shape: ShapeKind, count: Int)
    case blank
}
