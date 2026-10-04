import SwiftUI

// Walks through all 5 JournalPromptCatalog prompts in order, regardless of which one was tapped
// to get here — one combined entry at the end, not 5 separate ones. Unlike
// ThinkFirstReflectionView's prompts, answers here are optional: journaling shouldn't carry the
// same mandatory friction as the "do you really need AI" gate.
struct JournalGuidedFlowView: View {
    let onFinish: () -> Void

    @EnvironmentObject private var journalStore: JournalStore
    @Environment(\.dismiss) private var dismiss

    @State private var stepIndex = 0
    @State private var answers: [String] = Array(repeating: "", count: JournalPromptCatalog.all.count)
    @FocusState private var fieldFocused: Bool

    private var prompt: JournalPrompt { JournalPromptCatalog.all[stepIndex] }
    private var isLastStep: Bool { stepIndex == JournalPromptCatalog.all.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            progressBar

            ScrollView {
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.accentGreenDim)
                            .frame(width: 56, height: 56)
                        Image(systemName: prompt.icon)
                            .font(.system(size: 22))
                            .foregroundStyle(AppTheme.accentGreen)
                    }

                    VStack(spacing: 8) {
                        Text(prompt.question)
                            .font(.screenTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(prompt.description)
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    TextEditor(text: $answers[stepIndex])
                        .frame(height: 140)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .background(AppTheme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(.appBody)
                        .focused($fieldFocused)
                        .overlay(alignment: .topLeading) {
                            if answers[stepIndex].isEmpty {
                                Text("Type your thoughts here\u{2026}")
                                    .font(.appBody)
                                    .foregroundStyle(AppTheme.textTertiary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 18)
                                    .allowsHitTesting(false)
                            }
                        }

                    Text("\(answers[stepIndex].count)/500")
                        .font(.system(size: 10))
                        .foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(16)
            }

            PrimaryButton(title: isLastStep ? "Finish" : "Next") {
                fieldFocused = false
                if isLastStep {
                    finish()
                } else {
                    stepIndex += 1
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Journal")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: answers[stepIndex]) { _, newValue in
            if newValue.count > 500 {
                answers[stepIndex] = String(newValue.prefix(500))
            }
        }
    }

    private var progressBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(stepIndex + 1)/\(JournalPromptCatalog.all.count)")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 16)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle().fill(AppTheme.surface)
                    Rectangle()
                        .fill(AppTheme.accentGreen)
                        .frame(width: geometry.size.width * (Double(stepIndex + 1) / Double(JournalPromptCatalog.all.count)))
                }
            }
            .frame(height: 4)
        }
        .padding(.top, 8)
    }

    private func finish() {
        let sections = zip(JournalPromptCatalog.all, answers).compactMap { prompt, answer -> String? in
            let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            return "\(prompt.question)\n\(trimmed)"
        }
        guard !sections.isEmpty else {
            onFinish()
            return
        }
        let combinedBody = sections.joined(separator: "\n\n")
        let title = JournalComposeView.deriveTitle(from: answers.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? prompt.question)
        journalStore.add(title: title, body: combinedBody, category: .reflections)
        Analytics.track(.journalEntryCreated, [
            "category": JournalCategory.reflections.rawValue,
            "guided": true,
            "length": Analytics.lengthBucket(forWordCount: combinedBody.split(whereSeparator: \.isWhitespace).count),
        ])
        onFinish()
    }
}

#Preview {
    NavigationStack {
        JournalGuidedFlowView(onFinish: {})
            .environmentObject(JournalStore())
    }
}
