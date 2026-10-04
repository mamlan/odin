import Foundation

// Original prompts only, same policy as AssessmentItemBank — these draw on long-public-domain
// philosophical territory (personal identity, fairness, choice under uncertainty) but every
// scenario and its wording is written fresh for this app, not lifted from any specific textbook
// or author's phrasing. No right answer is tracked; the point is sitting with the question, not
// scoring it — closer to a journal prompt than a puzzle.
struct ThoughtExperiment: Identifiable, Hashable {
    let id: String
    let title: String
    let prompt: String
}

enum ThoughtExperimentBank {
    static let all: [ThoughtExperiment] = [
        ThoughtExperiment(
            id: "te1",
            title: "The Repaired Ship",
            prompt: "A wooden ship has every one of its planks replaced, one at a time, over many years, until not a single original plank remains. Is it still the same ship? What if someone collected all the old planks and rebuilt the original from them — which one, if either, is the \u{201C}real\u{201D} ship?"
        ),
        ThoughtExperiment(
            id: "te2",
            title: "The Five and the One",
            prompt: "A runaway trolley is heading toward five people tied to the track. You can pull a lever to divert it onto a side track, where it will kill one person instead. Is pulling the lever the right choice? Does your answer change if the one person is someone you know?"
        ),
        ThoughtExperiment(
            id: "te3",
            title: "The Copy Machine",
            prompt: "A machine can scan you completely and build an exact atom-for-atom copy somewhere else, while the original is destroyed in the process. Is the person who steps out the same person who stepped in, or a new person who merely remembers being you?"
        ),
        ThoughtExperiment(
            id: "te4",
            title: "The Unseen Choice",
            prompt: "If you could do something wrong with absolute certainty that no one — ever — would find out or be affected in any way you could trace, would it still be wrong to do it? What is wrongness actually attached to, if not consequences or discovery?"
        ),
        ThoughtExperiment(
            id: "te5",
            title: "The Fair Split",
            prompt: "Two people must split a sum of money. One proposes how to divide it; the other can only accept the split (both get the money) or reject it (neither gets anything). What's the fairest possible proposal, and would you actually accept less than half rather than get nothing?"
        ),
        ThoughtExperiment(
            id: "te6",
            title: "The Painless World",
            prompt: "Imagine a pill that removes your ability to feel any emotional pain, permanently, with no other side effects. Would taking it be a gift or a loss? What would you actually be giving up along with the pain?"
        ),
        ThoughtExperiment(
            id: "te7",
            title: "The Last Generation",
            prompt: "Suppose you learned, with total certainty, that humanity would go extinct 200 years from now no matter what anyone does. Would that change what you think is worth doing with your own life, starting today?"
        ),
        ThoughtExperiment(
            id: "te8",
            title: "The Honest Mirror",
            prompt: "If a stranger could see one unedited replay of your last year — every private thought and moment included — would you be more proud or more embarrassed of what they'd see? What does your answer tell you about the gap between how you act and how you want to be seen?"
        ),
        ThoughtExperiment(
            id: "te9",
            title: "The Borrowed Talent",
            prompt: "You're offered instant, perfect mastery of any one skill, downloaded directly into your mind with no practice required. Would the achievement feel like yours? Is the struggle to learn something part of what makes the result valuable, or just an obstacle in the way of it?"
        ),
        ThoughtExperiment(
            id: "te10",
            title: "The Infinite Library",
            prompt: "A library contains every book that could ever be written — including the true, detailed story of the rest of your life. Would you look for it? If you found and read it, would knowing your future change how you'd choose to live it?"
        ),
    ]
}
