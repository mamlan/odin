import SwiftUI

// Optional, unlike LogAIUseSheet's hypothesis field — the session already happened and already
// paid its XP regardless of whether this gets filled in. Reuses ActivityStore.logManualSolve
// rather than a new data path, so a reflection here shows up everywhere manual work already does
// (the timeline, the heatmap, skill levels, retrieval review).
struct SessionCompleteSheet: View {
    let record: FocusSessionRecord
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss
    @State private var reflection = ""
    @State private var accessState: AccessState = .notRequested

    private enum AccessState { case notRequested, opened, failed }

    // Finishing a Think First session — all of it — earns the chance to open the AI apps.
    private var earnedAccess: Bool {
        record.kind == .thinkFirst && record.wasFullyCompleted && appBlockingService.isAuthorized && appBlockingService.hasSelection
    }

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
                        Text(record.wasFullyCompleted ? "Session complete" : "Session ended")
                            .font(.screenTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(record.wasFullyCompleted ? "Great work." : "You stopped early \u{2014} every minute still counts.")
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

                    if earnedAccess { accessSection }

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

extension SessionCompleteSheet {
    @ViewBuilder
    fileprivate var accessSection: some View {
        let decision = FocusSessionActions.accessDecision(usageStore: usageStore, appBlockingService: appBlockingService)
        VStack(alignment: .leading, spacing: 10) {
            Text("Still need AI for this?")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            switch accessState {
            case .opened:
                Label("Your AI apps are open for about \(AIAccessGate.accessWindowMinutes) minutes.", systemImage: "lock.open")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.accentGreen)
            case .failed:
                Text("Odin couldn\u{2019}t set up the timer that closes them again, so they stay blocked. Check that Screen Time access is on, then try again.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.accentYellow)
                    .fixedSize(horizontal: false, vertical: true)
            case .notRequested:
                switch decision {
                case .open:
                    Text("You gave it a real try first. Opening your AI apps uses part of today\u{2019}s budget.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                    openButton("Open AI apps for \(AIAccessGate.accessWindowMinutes) min")
                case .needsOverride(let remaining):
                    Text("You\u{2019}ve used today\u{2019}s AI budget. An override opens your AI apps once more.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                    openButton("Use an override (\(remaining) left)")
                case .exhausted:
                    Text("You\u{2019}ve used today\u{2019}s AI budget and all your overrides, so your AI apps stay blocked until tomorrow.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func openButton(_ title: String) -> some View {
        SecondaryButton(title: title) {
            accessState = FocusSessionActions.openAIAccess(usageStore: usageStore, appBlockingService: appBlockingService) ? .opened : .failed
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
    .environmentObject(UsageStore())
    .environmentObject(AppBlockingService())
}
