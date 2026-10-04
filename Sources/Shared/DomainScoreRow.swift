import SwiftUI

// Shared between AssessmentResultsView (right after finishing a battery) and ReasoningView
// (looking back at a saved result later) — same row, same meaning, so a score reads identically
// in both places.
struct DomainScoreRow: View {
    let domain: AssessmentDomain
    let score: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: domain.iconName)
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.accentGreen)
                Text(domain.rawValue)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(Int(score))%")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.surface)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppTheme.accentGreen)
                        .frame(width: geometry.size.width * min(1, max(0, score / 100)))
                }
            }
            .frame(height: 6)
        }
    }
}

#Preview {
    VStack(spacing: 14) {
        DomainScoreRow(domain: .verbal, score: 75)
        DomainScoreRow(domain: .spatial, score: 40)
    }
    .padding()
    .background(AppTheme.background)
}
