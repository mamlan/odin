import Foundation

// The shape of the Think First guide: a category (Coding), a kind of task inside it (Debug) and
// what exactly is stuck (Error or crash). Each choice narrows the problem, and the three questions
// that follow come from the path chosen:
//
//   1. the task's opener   — pin down the problem
//   2. the focus's step    — the one move that most often unsticks this exact situation
//   3. the task's attempt  — take a real swing before asking anyone
//
// Everything is fixed text that ships with the app: nothing the person types is sent anywhere.
// The wording lives in ProblemGuideCatalog.

struct GuideStep: Equatable {
    let title: String
    let prompt: String
    let placeholder: String
    /// Shown only if the person asks for it.
    var hint: String?
}

struct GuideFocus: Identifiable, Equatable {
    let id: String
    let label: String
    let step: GuideStep
}

struct GuideTopic: Identifiable, Equatable {
    let id: String
    let label: String
    let detail: String
    let opener: GuideStep
    let focuses: [GuideFocus]
    let attempt: GuideStep
    /// What to ask an AI for if they still need one — help that leaves the thinking with them.
    let request: String
}

struct GuideCategory: Identifiable, Equatable {
    let id: String
    let label: String
    let detail: String
    let icon: String
    /// The skill a problem solved without AI counts toward, where one fits.
    let skill: ActivityCategory?
    let topics: [GuideTopic]
}

struct GuidePath: Equatable {
    let category: GuideCategory
    let topic: GuideTopic
    let focus: GuideFocus

    var steps: [GuideStep] { [topic.opener, focus.step, topic.attempt] }

    var breadcrumb: String { "\(category.label) \u{203A} \(topic.label) \u{203A} \(focus.label)" }

    /// The person's own work, laid out as a focused question they can paste into an AI app, ending
    /// with the kind of help they chose.
    func question(answers: [String], need: AINeed) -> String {
        var lines = ["I need help with: \(breadcrumb)", ""]
        for (step, answer) in zip(steps, answers) {
            let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            lines.append(step.title)
            lines.append(trimmed)
            lines.append("")
        }
        lines.append(need.request(for: topic))
        return lines.joined(separator: "\n")
    }
}

enum GuideAnswer {
    static let minimumWords = 3
    static let minimumCharacters = 12

    /// Enough to be a real thought rather than a tap-through.
    static func isEnough(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= minimumCharacters
            && trimmed.split(whereSeparator: \.isWhitespace).count >= minimumWords
    }
}
