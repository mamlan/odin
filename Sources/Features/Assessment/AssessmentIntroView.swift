import SwiftUI

struct AssessmentIntroView: View {
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var router: TabRouter
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTier: AssessmentTier?
    @State private var startedTier: AssessmentTier?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 36))
                            .foregroundStyle(AppTheme.accentGreen)
                        Text("Reasoning Check")
                            .font(.screenTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("A quick set of original questions across five areas — verbal, quantitative, spatial, reading, and problem solving. No AI grading, no percentiles, just a snapshot you can track over time.")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 8)

                    VStack(spacing: 12) {
                        tierCard(
                            tier: .quick,
                            title: "Quick",
                            duration: "~2 minutes",
                            detail: "1 question per domain, 5 total"
                        )
                        tierCard(
                            tier: .full,
                            title: "Full",
                            duration: "~8 minutes",
                            detail: "3 questions per domain, 15 total"
                        )
                    }

                    if let selectedTier {
                        Button {
                            startedTier = selectedTier
                        } label: {
                            Text("Start")
                                .font(.headline)
                                .foregroundStyle(AppTheme.background)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(AppTheme.accentGreen)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .navigationDestination(item: $startedTier) { tier in
                AssessmentSessionView(tier: tier)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onChange(of: router.dismissToken) { _, _ in
            dismiss()
        }
    }

    private func tierCard(tier: AssessmentTier, title: String, duration: String, detail: String) -> some View {
        Button {
            selectedTier = tier
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(detail)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Text(duration)
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textTertiary)
                Image(systemName: selectedTier == tier ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedTier == tier ? AppTheme.accentGreen : AppTheme.textTertiary)
            }
            .padding(14)
            .background(selectedTier == tier ? AppTheme.accentGreenDim : AppTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    AssessmentIntroView()
        .environmentObject(AssessmentStore())
        .environmentObject(XPStore())
        .environmentObject(TabRouter())
}
