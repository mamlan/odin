import SwiftUI

// Free practice over PuzzleBank, separate from the Daily Challenge mechanic — no streak, no
// once-a-day limit, just pick one and try it. Reuses the same bank rather than a second one,
// since a puzzle is a puzzle whether it's today's or practice.
struct LogicGamesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPuzzle: Puzzle?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(PuzzleBank.all) { puzzle in
                    Button {
                        selectedPuzzle = puzzle
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "puzzlepiece.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 36, height: 36)
                            Text(puzzle.prompt)
                                .font(.appBody)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(2)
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
        .navigationTitle("Logic Games")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .navigationDestination(item: $selectedPuzzle) { puzzle in
            LogicGameSolveView(puzzle: puzzle)
        }
    }
}

private struct LogicGameSolveView: View {
    let puzzle: Puzzle
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @Environment(\.dismiss) private var dismiss
    @State private var answerText = ""
    @State private var outcome: Outcome?
    @State private var showHint = false
    @State private var wrongAttempts = 0
    @State private var showAnswer = false
    @FocusState private var fieldFocused: Bool

    private enum Outcome { case correct, incorrect }

    // Practice has no streak at stake, so the answer is offered after fewer misses than in the
    // Daily Challenge.
    private static let wrongAttemptsBeforeReveal = 2

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(puzzle.prompt)
                    .scaledFont(size: 17, weight: .medium)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                TextField("Your answer", text: $answerText)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(AppTheme.textPrimary)
                    .font(.appBody)
                    .focused($fieldFocused)
                    .submitLabel(.done)
                    .onSubmit(checkAnswer)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                if outcome == .incorrect && !showAnswer {
                    Text("Not quite — try again.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.accentRed)
                } else if outcome == .correct {
                    Text("That's it.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.accentGreen)
                }

                PrimaryButton(title: "Check answer", isEnabled: !answerText.trimmingCharacters(in: .whitespaces).isEmpty && !showAnswer && outcome != .correct) {
                    checkAnswer()
                }

                if showHint {
                    Text(puzzle.hint)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                } else {
                    Button {
                        showHint = true
                    } label: {
                        Text("Show hint")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    .buttonStyle(.plain)
                }

                if showAnswer {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Answer")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(puzzle.answer)
                            .scaledFont(size: 17, weight: .semibold)
                            .foregroundStyle(AppTheme.accentGreen)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(AppTheme.surfaceGreenTinted)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else if wrongAttempts >= Self.wrongAttemptsBeforeReveal && outcome != .correct {
                    Button {
                        fieldFocused = false
                        withAnimation(.easeInOut(duration: 0.2)) { showAnswer = true }
                    } label: {
                        Text("Still stuck? Show the answer")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .underline()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func checkAnswer() {
        guard !showAnswer else { return }
        let isCorrect = PuzzleAnswerMatcher.isCorrect(answerText, for: puzzle)
        outcome = isCorrect ? .correct : .incorrect
        if isCorrect {
            // checkAnswer does nothing once the answer is shown, so this is their own solve.
            scoreLog.recordPuzzle()
            fieldFocused = false
        } else {
            wrongAttempts += 1
        }
    }
}

#Preview {
    NavigationStack {
        LogicGamesView()
            .environmentObject(ScoreLogStore())
    }
}
