import SwiftUI

// Reading practice: short passages with real questions — untimed, ungraded, and not recorded to
// AssessmentStore, since this is browsing for its own sake rather than a reasoning snapshot.
// Passages come from ContentService (a small bundled starter set, plus whatever has been
// downloaded), so the library can grow without an app update. Unfinished passages are listed first.
struct ReadingListView: View {
    @EnvironmentObject private var content: ContentService
    @EnvironmentObject private var progress: ReadingProgress
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPassage: ReadingContent?

    private var passages: [ReadingContent] {
        ReadingProgress.ordered(content.reading, completed: progress.completed)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                summary

                ForEach(passages) { passage in
                    Button {
                        selectedPassage = passage
                    } label: {
                        row(passage)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Reading")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        // Pulling down checks for new passages straight away instead of waiting for the next
        // automatic check.
        .refreshable { await content.refresh(force: true) }
        .navigationDestination(item: $selectedPassage) { passage in
            ReadingPassageDetailView(passage: passage)
        }
    }

    private var summary: some View {
        let finished = content.reading.filter { progress.isCompleted($0.id) }.count
        return Text("\(content.reading.count) passages \u{00B7} \(finished) finished")
            .font(.appCaption)
            .foregroundStyle(AppTheme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private func row(_ passage: ReadingContent) -> some View {
        let done = progress.isCompleted(passage.id)
        return HStack(spacing: 14) {
            Image(systemName: done ? "checkmark.circle.fill" : "book.fill")
                .font(.system(size: 18))
                .foregroundStyle(done ? AppTheme.accentGreen : AppTheme.textPrimary)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(passage.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                Text("\(passage.topicLabel) \u{00B7} Level \(passage.difficulty) \u{00B7} \(passage.questions.count) questions")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Finished" : "")
    }
}

private struct ReadingPassageDetailView: View {
    let passage: ReadingContent
    @EnvironmentObject private var progress: ReadingProgress
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIndex: [String: Int] = [:]
    @State private var revealed: Set<String> = []

    private var paragraphs: [String] {
        passage.text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(paragraphs.indices, id: \.self) { index in
                        Text(paragraphs[index])
                            .font(.appBody)
                            .lineSpacing(4)
                            .foregroundStyle(AppTheme.textPrimary.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                ForEach(passage.questions) { question in
                    questionCard(question)
                }

                sourceFooter
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle(passage.title)
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .onChange(of: revealed) { _, answered in
            guard answered.count == passage.questions.count else { return }
            progress.markCompleted(passage.id)
            scoreLog.recordReading()
        }
    }

    private func questionCard(_ question: ReadingQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.prompt)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 6) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { index, choice in
                    choiceRow(question: question, index: index, choice: choice)
                }
            }

            // The "why", shown once answered — the point of practice is learning from a miss.
            if revealed.contains(question.id) {
                Text(question.explanation)
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func choiceRow(question: ReadingQuestion, index: Int, choice: String) -> some View {
        let isRevealed = revealed.contains(question.id)
        let isSelected = selectedIndex[question.id] == index
        let isCorrect = index == question.correctIndex

        return Button {
            // One answer per question: once revealed it stays put.
            guard !isRevealed else { return }
            selectedIndex[question.id] = index
            revealed.insert(question.id)
        } label: {
            HStack {
                Text(choice)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if isRevealed && isSelected {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(isCorrect ? AppTheme.accentGreen : AppTheme.accentRed)
                } else if isRevealed && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.accentGreen)
                }
            }
            .padding(12)
            .background(isSelected ? AppTheme.accentGreenDim : AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityValue(isRevealed ? (isCorrect ? "Correct answer" : (isSelected ? "Your answer, incorrect" : "")) : "")
    }

    // Wikipedia text is CC BY-SA, which requires crediting it; public-domain works are credited
    // too. Original passages say so instead.
    private var sourceFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let credit = passage.source.creditLine {
                Text("Source: \(credit)")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let url = passage.source.linkURL {
                    Link("View the original", destination: url)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.accentGreen)
                }
            } else {
                Text("Written for Odin.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

#Preview {
    NavigationStack {
        ReadingListView()
            .environmentObject(ContentService())
            .environmentObject(ReadingProgress())
            .environmentObject(ScoreLogStore())
    }
}
