import SwiftUI

// "New Entry" — a freeform entry (saved as .notes) or a jump into the guided 5-prompt flow.
// Pushed rather than sheeted for the guided flow, same pattern as AssessmentIntroView ->
// AssessmentSessionView, so completing or cancelling the wizard doesn't stack a second sheet.
struct JournalComposeView: View {
    @EnvironmentObject private var journalStore: JournalStore
    @Environment(\.dismiss) private var dismiss

    @State private var body_ = ""
    @State private var startingGuidedFlow = false
    @FocusState private var fieldFocused: Bool

    private static let characterLimit = 2000

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(Date().formatted(date: .abbreviated, time: .omitted))
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)

                    VStack(alignment: .leading, spacing: 6) {
                        TextEditor(text: $body_)
                            .frame(height: 180)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .background(AppTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                            .font(.appBody)
                            .focused($fieldFocused)
                            .overlay(alignment: .topLeading) {
                                if body_.isEmpty {
                                    Text("What's on your mind?")
                                        .font(.appBody)
                                        .foregroundStyle(AppTheme.textTertiary)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 18)
                                        .allowsHitTesting(false)
                                }
                            }
                            .onChange(of: body_) { _, newValue in
                                if newValue.count > Self.characterLimit {
                                    body_ = String(newValue.prefix(Self.characterLimit))
                                }
                            }
                        Text("\(body_.count)/\(Self.characterLimit)")
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Add a prompt (optional)")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        VStack(spacing: 6) {
                            ForEach(JournalPromptCatalog.all) { prompt in
                                Button {
                                    fieldFocused = false
                                    startingGuidedFlow = true
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: prompt.icon)
                                            .font(.system(size: 15))
                                            .foregroundStyle(AppTheme.accentGreen)
                                            .frame(width: 24)
                                        Text(prompt.question)
                                            .font(.appBody)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Spacer()
                                    }
                                    .padding(12)
                                    .background(AppTheme.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    PrimaryButton(title: "Save Entry", isEnabled: !body_.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        save()
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .navigationTitle("New Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationDestination(isPresented: $startingGuidedFlow) {
                JournalGuidedFlowView { dismiss() }
            }
            .onTapGesture { fieldFocused = false }
        }
    }

    private func save() {
        let trimmed = body_.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        journalStore.add(title: Self.deriveTitle(from: trimmed), body: trimmed, category: .notes)
        Analytics.track(.journalEntryCreated, [
            "category": JournalCategory.notes.rawValue,
            "guided": false,
            "length": Analytics.lengthBucket(forWordCount: trimmed.split(whereSeparator: \.isWhitespace).count),
        ])
        dismiss()
    }

    // First line (or sentence, for a single long line), truncated — same "no real title field"
    // convention Notes-style apps use rather than asking for a separate title up front.
    static func deriveTitle(from body: String, limit: Int = 50) -> String {
        let firstLine = body.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? body
        let firstSentence = firstLine.split(separator: ".", maxSplits: 1).first.map(String.init) ?? firstLine
        let trimmed = firstSentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed.isEmpty ? "Journal Entry" : trimmed }
        let truncated = trimmed.prefix(limit)
        return "\(truncated)\u{2026}"
    }
}

#Preview {
    JournalComposeView()
        .environmentObject(JournalStore())
}
