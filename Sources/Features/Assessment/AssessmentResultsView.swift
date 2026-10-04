import SwiftUI

// Deliberately no percentile, no "smarter than X% of people" language anywhere — this is a
// self-referential baseline, not a validated norm-referenced instrument, and framing it that way
// would overclaim what a 5- or 15-item original battery can actually tell anyone.
struct AssessmentResultsView: View {
    let result: AssessmentResult
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.accentGreenDim)
                            .frame(width: 60, height: 60)
                        Image(systemName: "checkmark")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(AppTheme.accentGreen)
                    }
                    Text("Here's your snapshot")
                        .font(.screenTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("A starting point to track your own growth — not a judgment, and not a comparison against anyone else.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 12)

                VStack(spacing: 16) {
                    ForEach(AssessmentDomain.allCases) { domain in
                        if let score = result.score(for: domain) {
                            DomainScoreRow(domain: domain, score: score)
                        }
                    }
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.accentGreen)
                        Text("What this tells you")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    Text(insightText)
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                PrimaryButton(title: "Done", action: onDone)
            }
            .padding(16)
        }
        .screenBackground()
    }

    private var insightText: String {
        let scores: [(domain: AssessmentDomain, score: Double)] = AssessmentDomain.allCases.compactMap { domain in
            guard let score = result.score(for: domain) else { return nil }
            return (domain, score)
        }
        guard let strongest = scores.max(by: { $0.score < $1.score }),
              let weakest = scores.min(by: { $0.score < $1.score }),
              strongest.domain != weakest.domain else {
            return "Come back after a few focus sessions to see how this moves — one snapshot isn't enough to point at a pattern yet."
        }
        return "You did best on \(strongest.domain.rawValue.lowercased()) today (\(Int(strongest.score))%). \(weakest.domain.rawValue) had the most room to grow (\(Int(weakest.score))%) — a few focus sessions built around that kind of thinking could help before your next check-in."
    }
}

#Preview {
    AssessmentResultsView(
        result: AssessmentResult(id: UUID(), date: Date(), tier: .quick, domainScores: [
            "Verbal Reasoning": 80, "Quantitative Reasoning": 60, "Spatial Reasoning": 100,
            "Reading Comprehension": 67, "Problem Solving": 40,
        ]),
        onDone: {}
    )
}
