import Foundation

enum AssessmentDomain: String, CaseIterable, Codable, Identifiable {
    case verbal = "Verbal Reasoning"
    case quantitative = "Quantitative Reasoning"
    case spatial = "Spatial Reasoning"
    case readingComprehension = "Reading Comprehension"
    case problemSolving = "Problem Solving"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .verbal: return "text.quote"
        case .quantitative: return "number"
        case .spatial: return "square.on.square"
        case .readingComprehension: return "book.fill"
        case .problemSolving: return "puzzlepiece.extension.fill"
        }
    }

    var shortLabel: String {
        switch self {
        case .verbal: return "Verbal"
        case .quantitative: return "Quant"
        case .spatial: return "Spatial"
        case .readingComprehension: return "Reading"
        case .problemSolving: return "Problem Solving"
        }
    }
}
