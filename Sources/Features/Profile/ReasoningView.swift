import SwiftUI
import Charts

struct ReasoningView: View {
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var router: TabRouter
    @Environment(\.dismiss) private var dismiss
    @State private var showingIntro = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let latest = assessmentStore.latestResult {
                    latestCard(latest)
                    if assessmentStore.results.count > 1 {
                        trendCard
                    }
                    retakeSection
                } else {
                    emptyState
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Reasoning")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .sheet(isPresented: $showingIntro) { AssessmentIntroView() }
        .onChange(of: router.dismissToken) { _, _ in
            showingIntro = false
            dismiss()
        }
    }

    private func latestCard(_ result: AssessmentResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Latest snapshot")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(result.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            VStack(spacing: 12) {
                ForEach(AssessmentDomain.allCases) { domain in
                    if let score = result.score(for: domain) {
                        DomainScoreRow(domain: domain, score: score)
                    }
                }
            }
        }
        .cardStyle()
    }

    private var trendCard: some View {
        let sorted = assessmentStore.results.sorted { $0.date < $1.date }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Composite over time")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Chart(sorted) { result in
                LineMark(
                    x: .value("Date", result.date),
                    y: .value("Composite", result.composite)
                )
                .foregroundStyle(AppTheme.accentGreen)
                .symbol(Circle())
            }
            .chartYScale(domain: 0...100)
            .frame(height: 140)
        }
        .cardStyle()
    }

    private var retakeSection: some View {
        VStack(spacing: 8) {
            if assessmentStore.isEligibleForRetest {
                PrimaryButton(title: "Take again") { showingIntro = true }
            } else {
                Text("You can retake this in \(assessmentStore.daysUntilEligible) day\(assessmentStore.daysUntilEligible == 1 ? "" : "s")")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 36))
                .foregroundStyle(AppTheme.accentGreen)
            Text("No snapshot yet")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Take a short reasoning check to start tracking your verbal, quantitative, spatial, reading, and problem-solving skills over time.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "Start") { showingIntro = true }
        }
        .padding(.top, 40)
    }
}

#Preview {
    NavigationStack {
        ReasoningView()
            .environmentObject(AssessmentStore())
            .environmentObject(XPStore())
            .environmentObject(TabRouter())
    }
}
