import Foundation

enum AssessmentTier: String, Codable {
    case quick
    case full
}

struct AssessmentResult: Codable, Identifiable {
    let id: UUID
    let date: Date
    let tier: AssessmentTier
    // Keyed by AssessmentDomain.rawValue rather than the enum directly — Codable dictionaries
    // need a String/Int key, and this avoids a custom coding-key dance for an enum key.
    let domainScores: [String: Double]

    var composite: Double {
        guard !domainScores.isEmpty else { return 0 }
        return domainScores.values.reduce(0, +) / Double(domainScores.count)
    }

    func score(for domain: AssessmentDomain) -> Double? {
        domainScores[domain.rawValue]
    }
}
