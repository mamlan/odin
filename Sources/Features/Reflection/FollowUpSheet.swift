import SwiftUI

// Asked after a visit to an AI app: was the guess right, and what was learned? "Later" keeps the
// question; "Skip" drops it.
struct FollowUpSheet: View {
    let followUp: AIFollowUp

    @EnvironmentObject private var followUpStore: FollowUpStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var xpStore: XPStore
    @Environment(\.dismiss) private var dismiss

    @State private var verdict: AIFollowUp.Verdict?
    @State private var learned = ""
    @FocusState private var fieldFocused: Bool

    private var canSave: Bool { verdict != nil && GuideAnswer.isEnough(learned) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(followUp.breadcrumb)
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your guess before asking")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(followUp.guess)
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Was your guess right?")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        ForEach(AIFollowUp.Verdict.allCases) { option in
                            verdictRow(option)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(followUp.need.learningPrompt)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        TextEditor(text: $learned)
                            .frame(height: 110)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .background(AppTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(.appBody)
                            .focused($fieldFocused)
                            .accessibilityLabel(followUp.need.learningPrompt)
                        Text("Saved to your journal.")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textTertiary)
                    }

                    PrimaryButton(title: "Save", isEnabled: canSave, action: save)
                    SecondaryButton(title: "Skip this one", action: close)
                }
                .padding(16)
            }
            .screenBackground()
            .navigationTitle("How did it go?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Later") { dismiss() } }
            }
        }
    }

    private func verdictRow(_ option: AIFollowUp.Verdict) -> some View {
        Button {
            verdict = option
            fieldFocused = false
        } label: {
            HStack {
                Text(option.rawValue)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: verdict == option ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(verdict == option ? AppTheme.accentGreen : AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background(verdict == option ? AppTheme.surfaceGreenTinted : AppTheme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(verdict == option ? .isSelected : [])
    }

    private func save() {
        guard let verdict, canSave else { return }
        journalStore.add(
            title: followUp.journalTitle,
            body: followUp.journalBody(verdict: verdict, learned: learned),
            category: .reflections
        )
        xpStore.award(10, reason: "Reflected on AI help")
        close()
    }

    private func close() {
        FollowUpNotificationService.cancel(followUp.id)
        followUpStore.remove(followUp.id)
        dismiss()
    }
}

#Preview {
    FollowUpSheet(followUp: AIFollowUp(dueAt: Date(), draft: .init(
        task: "Debug",
        breadcrumb: "Coding \u{203A} Debug \u{203A} Error or crash",
        guess: "The list is empty before the data loads",
        need: .hint
    )))
    .environmentObject(FollowUpStore())
    .environmentObject(JournalStore())
    .environmentObject(XPStore())
}
