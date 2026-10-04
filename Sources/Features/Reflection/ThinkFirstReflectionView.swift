import SwiftUI
import FamilyControls

// The real "think it through before you open it" flow — presented when ShieldActionExtension
// defers here after "I need this" is tapped on the actual iOS block screen (see
// AppBlockingService.consumePendingReflection / grantAccessAfterReflection). Three short prompts,
// then a real choice: continue to the app, or decide the third prompt already answered the
// question. Either branch logs something real — this is the flow LogAIUseSheet's hypothesis
// field always pointed toward; friction lives here, at the moment of reaching for AI, not
// deferred and reconciled after the fact.
struct ThinkFirstReflectionView: View {
    enum Outcome {
        case continuedToApp(bestGuess: String)
        case resolvedWithoutAI(bestGuess: String)
    }

    let target: PendingReflectionTarget?
    /// nil means cancelled — no shield change, nothing logged.
    let onFinish: (Outcome?) -> Void

    private enum Step: Int, CaseIterable {
        case problem, tried, guess, decision
    }

    @State private var step: Step = .problem
    @State private var problem = ""
    @State private var tried = ""
    @State private var guess = ""
    @FocusState private var fieldFocused: Bool

    private static let minimumCharacters = 10
    private static let minimumWords = 2

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                progressBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        targetHeader
                        stepContent
                    }
                    .padding(16)
                }

                footer
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { onFinish(nil) }
                }
            }
        }
    }

    // MARK: Chrome

    private var progressBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(AppTheme.surface)
                Rectangle()
                    .fill(AppTheme.accentGreen)
                    .frame(width: geometry.size.width * (Double(step.rawValue) / Double(Step.allCases.count - 1)))
            }
        }
        .frame(height: 4)
    }

    @ViewBuilder
    private var targetHeader: some View {
        HStack(spacing: 10) {
            targetLabel
                .labelStyle(.titleAndIcon)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            Spacer()
        }
    }

    @ViewBuilder
    private var targetLabel: some View {
        switch target {
        case .application(let token):
            Label(token)
        case .webDomain(let token):
            Label(token)
        case .category(let token):
            Label(token)
        case nil:
            Label("An AI app", systemImage: "app.fill")
        }
    }

    // MARK: Steps

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .problem:
            promptStep(
                title: "What are you trying to solve?",
                subtitle: "Describe the problem in your own words before reaching for AI.",
                text: $problem
            )
        case .tried:
            promptStep(
                title: "What have you already tried?",
                subtitle: "Even a partial attempt counts — what did you try, and where did it fall short?",
                text: $tried
            )
        case .guess:
            promptStep(
                title: "What's your best guess at the answer?",
                subtitle: "Take a real swing at it. Writing this out often gets you most of the way there.",
                text: $guess
            )
        case .decision:
            decisionStep
        }
    }

    private func promptStep(title: String, subtitle: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Text(subtitle)
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)

            TextEditor(text: text)
                .frame(height: 140)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(AppTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(AppTheme.textPrimary)
                .font(.appBody)
                .focused($fieldFocused)
        }
    }

    private var decisionStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("So — do you still need AI for this?")
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Your best guess: \u{201C}\(guess)\u{201D}")
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(spacing: 10) {
                Button {
                    onFinish(.resolvedWithoutAI(bestGuess: guess))
                } label: {
                    Text("Actually, I've got it")
                        .font(.headline)
                        .foregroundStyle(AppTheme.onAccentGreen)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppTheme.accentGreen)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    onFinish(.continuedToApp(bestGuess: guess))
                } label: {
                    Text("Continue to the app")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppTheme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Footer

    @ViewBuilder
    private var footer: some View {
        if step != .decision {
            PrimaryButton(title: "Next", isEnabled: isCurrentStepValid) {
                fieldFocused = false
                if let next = Step(rawValue: step.rawValue + 1) { step = next }
            }
            .padding(16)
        }
    }

    private var isCurrentStepValid: Bool {
        switch step {
        case .problem: return isValid(problem)
        case .tried: return isValid(tried)
        case .guess: return isValid(guess)
        case .decision: return true
        }
    }

    private func isValid(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= Self.minimumCharacters && trimmed.split(separator: " ").count >= Self.minimumWords
    }
}

#Preview {
    ThinkFirstReflectionView(target: nil, onFinish: { _ in })
}
