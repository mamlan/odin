import SwiftUI

// Reuses AssessmentItemBank's reading passages (already original content written for this app)
// as standalone reading practice — untimed, ungraded, and not recorded to AssessmentStore, since
// this is browsing for its own sake rather than a reasoning snapshot.
struct ReadingListView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPassage: AssessmentItemBank.ReadingPassage?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(AssessmentItemBank.readingPassages, id: \.id) { passage in
                    Button {
                        selectedPassage = passage
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "book.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 36, height: 36)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(title(for: passage))
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(passage.questions.count) questions")
                                    .font(.appCaption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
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
        .navigationDestination(item: $selectedPassage) { passage in
            ReadingPassageDetailView(passage: passage, title: title(for: passage))
        }
    }

    // AssessmentItemBank.ReadingPassage has no title field of its own (it's built for assessment
    // items, which only ever show the full passage inline, never a list) — mapped locally here
    // rather than adding a field the Assessment feature itself has no use for.
    private func title(for passage: AssessmentItemBank.ReadingPassage) -> String {
        switch passage.id {
        case "r-bioluminescence": return "Bioluminescence"
        case "r-printing-press": return "The Printing Press"
        default: return "Reading passage"
        }
    }
}

private struct ReadingPassageDetailView: View {
    let passage: AssessmentItemBank.ReadingPassage
    let title: String
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIndex: [String: Int] = [:]
    @State private var revealed: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(passage.text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()

                ForEach(passage.questions, id: \.id) { question in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(question.prompt)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)

                        VStack(spacing: 6) {
                            ForEach(Array(question.choices.enumerated()), id: \.offset) { index, choice in
                                choiceRow(question: question, index: index, choice: choice)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func choiceRow(question: AssessmentItemBank.VerbalItem, index: Int, choice: String) -> some View {
        let isRevealed = revealed.contains(question.id)
        let isSelected = selectedIndex[question.id] == index
        let isCorrect = index == question.correctIndex

        return Button {
            selectedIndex[question.id] = index
            revealed.insert(question.id)
        } label: {
            HStack {
                Text(choice)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textPrimary)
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
    }
}

extension AssessmentItemBank.ReadingPassage: Identifiable {}

#Preview {
    NavigationStack {
        ReadingListView()
    }
}
