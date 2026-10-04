import SwiftUI

// Optional, unlike LogAIUseSheet's hypothesis field — the session already happened and already
// paid its XP regardless of whether this gets filled in. Reuses ActivityStore.logManualSolve
// rather than a new data path, so a reflection here shows up everywhere manual work already does
// (the timeline, the heatmap, skill levels, retrieval review).
struct SessionCompleteSheet: View {
    let record: FocusSessionRecord
    @EnvironmentObject private var activityStore: ActivityStore
    @Environment(\.dismiss) private var dismiss
    @State private var reflection = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.accentGreenDim)
                                .frame(width: 64, height: 64)
                            Image(systemName: "checkmark")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(AppTheme.accentGreen)
                        }
                        Text("Session complete")
                            .font(.screenTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Great work.")
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("What did you figure out yourself?")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        TextEditor(text: $reflection)
                            .frame(height: 100)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(.appBody)
                    }

                    PrimaryButton(title: "Save") {
                        let trimmed = reflection.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            activityStore.logManualSolve(trimmed, category: record.category)
                        }
                        dismiss()
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Skip") { dismiss() } }
            }
        }
    }
}

#Preview {
    SessionCompleteSheet(record: FocusSessionRecord(
        id: UUID(),
        completedAt: Date(),
        reason: .stuck,
        category: .programming,
        plannedMinutes: 60,
        actualMinutes: 60,
        wasFullyCompleted: true
    ))
    .environmentObject(ActivityStore())
}
