import SwiftUI

// The actual solving screen for the Think tab's "Daily Challenge" card — this is the same
// puzzle/streak mechanic PuzzleStore has always driven, just reached via "Start ->" on a preview
// card now instead of being the whole tab.
struct DailyChallengeSolveView: View {
    @EnvironmentObject private var puzzleStore: PuzzleStore
    @EnvironmentObject private var scoreLog: ScoreLogStore
    @EnvironmentObject private var xpStore: XPStore
    @Environment(\.dismiss) private var dismiss

    @State private var answerText = ""
    @State private var showedWrongAnswer = false
    @State private var showHint = false
    @State private var hasAttempted = false
    @State private var wrongAttempts = 0
    @State private var hasAttemptedCount = 0
    @State private var showAnswer = false
    @FocusState private var answerFieldFocused: Bool

    // After this many wrong checks the correct answer becomes available on request — still the
    // person's choice to look, and looking forfeits today's streak/XP (see revealAnswer).
    private static let wrongAttemptsBeforeReveal = 3

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 16)

            // The card sits in the vertical middle of the space between the header and the
            // button; scrolls only if the keyboard or large text leaves too little room.
            GeometryReader { geometry in
                ScrollView {
                    Group {
                        if puzzleStore.solvedToday {
                            solvedCard
                        } else {
                            puzzleCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .center)
                }
                .scrollDismissesKeyboard(.interactively)
            }

            if !puzzleStore.solvedToday {
                PrimaryButton(title: "Check answer", isEnabled: canCheck) {
                    checkAnswer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .onTapGesture { answerFieldFocused = false }
    }

    private var canCheck: Bool {
        !answerText.trimmingCharacters(in: .whitespaces).isEmpty && !showAnswer
    }

    private var header: some View {
        HStack {
            Text("Daily Challenge")
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.accentGreen)
                Text("\(puzzleStore.streak)")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textPrimary)
            }
        }
    }

    private var puzzleCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(puzzleStore.todaysPuzzle.prompt)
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
                .focused($answerFieldFocused)
                .submitLabel(.done)
                .onSubmit(checkAnswer)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .disabled(showAnswer)

            if showedWrongAnswer && !showAnswer {
                Text("Not quite — try again.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.accentRed)
            }

            if showHint {
                Text(puzzleStore.todaysPuzzle.hint)
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            } else if hasAttempted {
                Button {
                    showHint = true
                } label: {
                    Text("Show hint")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
            } else {
                // Hint stays hidden until a real guess has been checked — free hints skip the
                // struggle that makes the puzzle worth anything (see PAUSE / desirable-difficulty
                // research discussed with the product owner).
                Text("Try an answer first — the hint unlocks after.")
                    .scaledFont(size: 11)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            answerReveal
        }
        .cardStyle()
    }

    @ViewBuilder
    private var answerReveal: some View {
        if showAnswer {
            VStack(alignment: .leading, spacing: 4) {
                Text("Answer")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                Text(puzzleStore.todaysPuzzle.answer)
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(AppTheme.accentGreen)
                Text("Revealed answers don\u{2019}t count toward your streak or earn XP. A new challenge arrives tomorrow.")
                    .scaledFont(size: 11)
                    .foregroundStyle(AppTheme.textTertiary)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(AppTheme.surfaceGreenTinted)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else if wrongAttempts >= Self.wrongAttemptsBeforeReveal {
            Button {
                answerFieldFocused = false
                withAnimation(.easeInOut(duration: 0.2)) { showAnswer = true }
                Analytics.track(.dailyChallengeAnswerRevealed, ["wrong_attempts": wrongAttempts])
            } label: {
                Text("Still stuck? Show the answer")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .underline()
            }
            .buttonStyle(.plain)
        }
    }

    private var solvedCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 60, height: 60)
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            Text("Solved for today")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Come back tomorrow for the next one.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .cardStyle(greenTinted: true)
    }

    private func checkAnswer() {
        // Once the answer has been shown, typing it in must not earn the streak or XP.
        guard !showAnswer else { return }
        hasAttempted = true
        hasAttemptedCount += 1
        let wasAlreadySolved = puzzleStore.solvedToday
        let wasCorrect = puzzleStore.submitAnswer(answerText)
        showedWrongAnswer = !wasCorrect
        if !wasCorrect { wrongAttempts += 1 }
        Analytics.track(.dailyChallengeAttempt, ["correct": wasCorrect, "attempt_number": hasAttemptedCount])
        if wasCorrect {
            answerFieldFocused = false
            if !wasAlreadySolved {
                scoreLog.recordPuzzle()
                xpStore.award(10, reason: "Solved the daily puzzle")
                Analytics.track(.dailyChallengeSolved, ["wrong_attempts_before": wrongAttempts])
            }
        }
    }
}

#Preview {
    NavigationStack {
        DailyChallengeSolveView()
            .environmentObject(PuzzleStore())
            .environmentObject(ScoreLogStore())
            .environmentObject(XPStore())
    }
}
