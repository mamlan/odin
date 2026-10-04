import SwiftUI

// Same "attempt before reveal" shape as the puzzle hint and LogAIUseSheet's hypothesis field —
// the generation/self-explanation effect only works if you actually try to produce the answer
// yourself before seeing it, not just read it.
struct ReviewSheet: View {
    let item: ReviewItem

    @EnvironmentObject private var reviewStore: ReviewStore
    @EnvironmentObject private var xpStore: XPStore
    @Environment(\.dismiss) private var dismiss

    @State private var recallAttempt = ""
    @State private var revealed = false
    @FocusState private var fieldFocused: Bool

    private var hasValidAttempt: Bool {
        let trimmed = recallAttempt.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 10
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Remember this?")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(item.prompt)
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Try to recall it before looking")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        TextEditor(text: $recallAttempt)
                            .frame(height: 80)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(.system(size: 13))
                            .focused($fieldFocused)
                            .disabled(revealed)
                    }

                    if revealed {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("What you actually wrote")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(item.answer)
                                .font(.system(size: 14))
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                        .padding(12)
                        .cardStyle(greenTinted: true)

                        primaryButton("Got it — +10 XP") {
                            reviewStore.markReviewed(item)
                            xpStore.award(10, reason: "Reviewed a past solve")
                            dismiss()
                        }
                    } else {
                        primaryButton("Reveal") {
                            fieldFocused = false
                            revealed = true
                        }
                        .disabled(!hasValidAttempt)
                        .opacity(hasValidAttempt ? 1 : 0.5)
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .navigationTitle("Recall")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.onAccentGreen)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(AppTheme.accentGreen)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ReviewSheet(item: ReviewItem(
        id: "preview",
        date: Date(),
        prompt: "On Sep 20 you logged something you solved (Programming). What was it?",
        category: .programming,
        answer: "Fixed the off-by-one error in the pagination logic by tracing through with a small example."
    ))
    .environmentObject(ReviewStore())
    .environmentObject(XPStore())
}
