import SwiftUI
import UIKit
import FamilyControls

// The real "think it through before you open it" flow — presented when Odin is opened after
// "Think it through" is tapped on the shield (see AppBlockingService.consumePendingReflection /
// grantAccessWindow). The person narrows their problem (category, kind of task, what is stuck),
// says what they want from the AI (see AINeed), answers three questions written for that exact
// path (see ProblemGuide), then makes a real choice: continue to the app, or decide their own work
// already answered it. Continuing leaves a follow-up for afterwards (see AIFollowUp).
struct ThinkFirstReflectionView: View {
    enum Outcome {
        case continuedToApp(AIFollowUp.Draft)
        case resolvedWithoutAI(bestGuess: String, skill: ActivityCategory?)
    }

    let target: PendingReflectionTarget?
    /// Whether continuing to the app is free, costs an override, or isn't possible today.
    var access: AIAccessGate.Decision = .open
    /// nil means cancelled — no shield change, nothing logged.
    let onFinish: (Outcome?) -> Void

    private enum Screen: Int, CaseIterable {
        case category, topic, focus, need, opener, narrow, attempt, decision

        /// Which of the three written answers this screen collects.
        var answerIndex: Int? {
            switch self {
            case .opener: return 0
            case .narrow: return 1
            case .attempt: return 2
            default: return nil
            }
        }
    }

    @State private var screen: Screen = .category
    @State private var category: GuideCategory?
    @State private var topic: GuideTopic?
    @State private var stuckOn: GuideFocus?
    @State private var need: AINeed?
    @State private var answers = ["", "", ""]
    @State private var showingHint = false
    @State private var copied = false
    @FocusState private var fieldFocused: Bool

    private var path: GuidePath? {
        guard let category, let topic, let stuckOn else { return nil }
        return GuidePath(category: category, topic: topic, focus: stuckOn)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                progressBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        targetHeader
                        if !trail.isEmpty { trailText }
                        screenContent
                    }
                    .padding(16)
                }
                // Each screen starts at its own top, not wherever the last one was scrolled to.
                .id(screen)

                footer
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if screen != .category {
                        Button("Back") { go(to: Screen(rawValue: screen.rawValue - 1)) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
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
                    .frame(width: geometry.size.width * (Double(screen.rawValue) / Double(Screen.allCases.count - 1)))
            }
        }
        .frame(height: 4)
        .animation(.easeOut(duration: 0.2), value: screen)
        .accessibilityHidden(true)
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

    // What has been narrowed down so far, as of the screen being shown.
    private var trail: [String] {
        var parts: [String] = []
        if screen.rawValue > Screen.category.rawValue, let category { parts.append(category.label) }
        if screen.rawValue > Screen.topic.rawValue, let topic { parts.append(topic.label) }
        if screen.rawValue > Screen.focus.rawValue, let stuckOn { parts.append(stuckOn.label) }
        return parts
    }

    private var trailText: some View {
        Text(trail.joined(separator: " \u{203A} "))
            .font(.statLabel)
            .foregroundStyle(AppTheme.accentGreen)
    }

    // MARK: Screens

    @ViewBuilder
    private var screenContent: some View {
        switch screen {
        case .category:
            heading("What kind of problem is it?", "Pick the closest one. The questions that follow are written for it.")
            ForEach(ProblemGuideCatalog.categories) { option in
                choice(option.label, detail: option.detail, icon: option.icon, isSelected: category?.id == option.id) {
                    select(option)
                }
            }
        case .topic:
            heading("What are you trying to do?", nil)
            ForEach(category?.topics ?? []) { option in
                choice(option.label, detail: option.detail, isSelected: topic?.id == option.id) {
                    select(option)
                }
            }
        case .focus:
            heading("Where exactly are you stuck?", nil)
            ForEach(topic?.focuses ?? []) { option in
                choice(option.label, isSelected: stuckOn?.id == option.id) {
                    select(option)
                }
            }
        case .need:
            heading("What do you want from the AI?", "This shapes the question you can take with you.")
            ForEach(AINeed.allCases) { option in
                choice(option.label, detail: option.detail, isSelected: need == option) {
                    select(option)
                }
            }
            if need == .answer { tryFirstSuggestion }
        case .opener, .narrow, .attempt:
            if let path, let index = screen.answerIndex {
                writingStep(path.steps[index], number: index + 1, text: $answers[index])
            }
        case .decision:
            if let path { decision(path) }
        }
    }

    private func heading(_ title: String, _ subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.screenTitle)
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func choice(_ title: String, detail: String? = nil, icon: String? = nil, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(AppTheme.accentGreen)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    if let detail {
                        Text(detail)
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(greenTinted: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // Shown when they ask for the answer outright: suggest the smaller help first, without
    // refusing them the answer.
    private var tryFirstSuggestion: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Try it yourself first?")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("You\u{2019}ll remember more if you work it out. A hint keeps the solving with you.")
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "Ask for a hint instead") { select(AINeed.hint) }
            SecondaryButton(title: "I need the answer") { go(to: .opener) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(greenTinted: true)
    }

    private func writingStep(_ step: GuideStep, number: Int, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("QUESTION \(number) OF \(answers.count)")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textTertiary)
            heading(step.title, step.prompt)

            TextEditor(text: text)
                .frame(height: 140)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(AppTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(AppTheme.textPrimary)
                .font(.appBody)
                .focused($fieldFocused)
                .accessibilityLabel(step.prompt)

            Text("For example: \(step.placeholder)")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            if let hint = step.hint {
                if showingHint {
                    Label(hint, systemImage: "lightbulb")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle(greenTinted: true)
                } else {
                    Button("Stuck? Show a nudge") { showingHint = true }
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)
                        .frame(minHeight: 44)
                }
            }
        }
    }

    private func decision(_ path: GuidePath) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            heading("So \u{2014} do you still need AI for this?", "Here\u{2019}s what you worked out.")

            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(path.steps.enumerated()), id: \.offset) { index, step in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.title)
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(answers[index])
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()

            if access != .exhausted, let need {
                VStack(alignment: .leading, spacing: 6) {
                    Text("You\u{2019}re asking for: \(need.label.lowercased())")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textSecondary)
                    if need == .answer {
                        Button("You\u{2019}ve done the work. Make it a hint?") {
                            self.need = .hint
                            copied = false
                        }
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.accentGreen)
                            .frame(minHeight: 44)
                    }
                }
            }

            VStack(spacing: 10) {
                PrimaryButton(title: "Actually, I\u{2019}ve got it") {
                    onFinish(.resolvedWithoutAI(bestGuess: answers[2], skill: path.category.skill))
                }

                if access != .exhausted {
                    // Taking their own work into the AI gets a better answer than a bare
                    // question, and asks for help rather than for the thinking to be done.
                    // It sits above "Continue", which closes this screen.
                    Button {
                        UIPasteboard.general.string = path.question(answers: answers, need: need ?? .hint)
                        copied = true
                    } label: {
                        Label(copied ? "Copied. Paste it into your AI app." : "Copy my notes as a question",
                              systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.accentGreen)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)

                    SecondaryButton(title: continueTitle) {
                        onFinish(.continuedToApp(AIFollowUp.Draft(
                            task: path.topic.label, breadcrumb: path.breadcrumb,
                            guess: answers[2], need: need ?? .hint
                        )))
                    }
                }
            }

            Text(access == .exhausted ? accessNote : "\(accessNote) Afterwards, Odin asks how it went.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var continueTitle: String {
        switch access {
        case .open, .exhausted: return "Continue to the app"
        case .needsOverride(let remaining): return "Use an override (\(remaining) left)"
        }
    }

    private var accessNote: String {
        switch access {
        case .open:
            return "Continuing opens your AI apps for about \(AIAccessGate.accessWindowMinutes) minutes."
        case .needsOverride:
            return "You\u{2019}ve used today\u{2019}s AI budget. An override opens your AI apps for about \(AIAccessGate.accessWindowMinutes) minutes."
        case .exhausted:
            return "You\u{2019}ve used today\u{2019}s AI budget and all your overrides, so your AI apps stay blocked until tomorrow."
        }
    }

    // MARK: Moving between screens

    // A different choice makes the later ones, and anything written for them, no longer apply.
    private func select(_ option: GuideCategory) {
        if category?.id != option.id {
            category = option
            topic = nil
            stuckOn = nil
            need = nil
            answers = ["", "", ""]
        }
        go(to: .topic)
    }

    private func select(_ option: GuideTopic) {
        if topic?.id != option.id {
            topic = option
            stuckOn = nil
            answers = ["", "", ""]
        }
        go(to: .focus)
    }

    private func select(_ option: GuideFocus) {
        if stuckOn?.id != option.id {
            stuckOn = option
            answers[1] = ""
        }
        go(to: .need)
    }

    private func select(_ option: AINeed) {
        need = option
        copied = false
        // Asking for the answer stops here first, to suggest trying (see tryFirstSuggestion).
        if option != .answer { go(to: .opener) }
    }

    private func go(to next: Screen?) {
        guard let next else { return }
        fieldFocused = false
        showingHint = false
        copied = false
        screen = next
    }

    // MARK: Footer

    @ViewBuilder
    private var footer: some View {
        if let index = screen.answerIndex {
            let ready = GuideAnswer.isEnough(answers[index])
            VStack(spacing: 8) {
                if !ready {
                    Text("Write at least a few words to continue.")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                PrimaryButton(title: "Next", isEnabled: ready) {
                    go(to: Screen(rawValue: screen.rawValue + 1))
                }
            }
            .padding(16)
        }
    }
}

#Preview {
    ThinkFirstReflectionView(target: nil, onFinish: { _ in })
}
