import Foundation

// Original content only — no item here reproduces a commercial or research instrument. Verbal
// analogies and problem-solving items are written fresh; two of the problem-solving items are
// traditional folk puzzles (the rope-burning timer, the farmer's sheep) with no identifiable
// single rights-holder, in the same category as a riddle passed around for generations — distinct
// from reproducing a specific researcher's or publisher's copyrighted test. Reading passages are
// written entirely for this app, so there's no sourcing question at all.
enum AssessmentItemBank {
    struct VerbalItem: Hashable {
        let id: String
        let prompt: String
        let choices: [String]
        let correctIndex: Int
    }

    struct ProblemSolvingItem {
        let id: String
        let prompt: String
        let choices: [String]
        let correctIndex: Int
    }

    struct ReadingPassage: Hashable {
        let id: String
        let text: String
        let questions: [VerbalItem]
    }

    static let verbal: [VerbalItem] = [
        VerbalItem(id: "v1", prompt: "Hot is to Cold as Fast is to ___", choices: ["Slow", "Quick", "Warm", "Loud"], correctIndex: 0),
        VerbalItem(id: "v2", prompt: "Author is to Book as Composer is to ___", choices: ["Symphony", "Painting", "Sculpture", "Recipe"], correctIndex: 0),
        VerbalItem(id: "v3", prompt: "Puppy is to Dog as Kitten is to ___", choices: ["Cat", "Bird", "Mouse", "Fish"], correctIndex: 0),
        VerbalItem(id: "v4", prompt: "Thermometer is to Temperature as Scale is to ___", choices: ["Weight", "Time", "Distance", "Sound"], correctIndex: 0),
        VerbalItem(id: "v5", prompt: "Chapter is to Book as Scene is to ___", choices: ["Play", "Word", "Sentence", "Page"], correctIndex: 0),
        VerbalItem(id: "v6", prompt: "Doctor is to Patient as Teacher is to ___", choices: ["Student", "School", "Lesson", "Book"], correctIndex: 0),
        VerbalItem(id: "v7", prompt: "Key is to Lock as Password is to ___", choices: ["Account", "Door", "Letter", "Number"], correctIndex: 0),
        VerbalItem(id: "v8", prompt: "Seed is to Tree as Egg is to ___", choices: ["Bird", "Nest", "Feather", "Sky"], correctIndex: 0),
    ]

    static let problemSolving: [ProblemSolvingItem] = [
        ProblemSolvingItem(
            id: "p1",
            prompt: "A pen and a notebook together cost $11. The notebook costs $10 more than the pen. How much does the pen cost?",
            choices: ["$0.50", "$1.00", "$1.50", "$5.50"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p2",
            prompt: "If it takes 4 machines 4 minutes to make 4 widgets, how long would it take 100 machines to make 100 widgets?",
            choices: ["4 minutes", "100 minutes", "25 minutes", "400 minutes"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p3",
            prompt: "A patch of lily pads doubles in size every day. It takes 30 days to cover an entire pond. How many days would it take to cover half the pond?",
            choices: ["29 days", "15 days", "28 days", "20 days"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p4",
            prompt: "You have two ropes and a lighter. Each rope takes exactly 1 hour to burn completely, but burns unevenly along its length. How can you measure exactly 45 minutes?",
            choices: [
                "Light both ends of rope 1 and one end of rope 2 at the same time; when rope 1 finishes, light the other end of rope 2",
                "Light one end of each rope at the same time and wait for both to finish",
                "Cut each rope in half and burn the four pieces one at a time",
                "Light one end of rope 1, and once it's half burned, light rope 2",
            ],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p5",
            prompt: "A farmer has 17 sheep. All but 9 die. How many are left?",
            choices: ["9", "8", "17", "0"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p6",
            prompt: "You're running a race and you pass the person in 2nd place. What place are you in now?",
            choices: ["2nd", "1st", "3rd", "Can't tell"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p7",
            prompt: "Emily's father has four daughters. Three of them are named April, May, and June. What is the fourth daughter's name?",
            choices: ["Emily", "July", "August", "Unknown"],
            correctIndex: 0
        ),
        ProblemSolvingItem(
            id: "p8",
            prompt: "A man builds a house with all four walls facing south. A bear walks past it. What color is the bear?",
            choices: ["White", "Black", "Brown", "Cannot be determined"],
            correctIndex: 0
        ),
    ]

    static let readingPassages: [ReadingPassage] = [
        ReadingPassage(
            id: "r-bioluminescence",
            text: """
            Deep beneath the ocean's surface, where sunlight never reaches, many creatures produce their own light through a chemical reaction called bioluminescence. Anglerfish dangle a glowing lure above their mouths to attract prey in the darkness. Some species of squid release clouds of glowing ink to confuse predators, buying precious seconds to escape. Scientists estimate that the vast majority of deep-sea animals can produce light in some form, making bioluminescence one of the most common forms of communication on the planet, even though it remains largely invisible to humans unless we bring specialized cameras into the depths. Researchers continue to study how these organisms produce light so efficiently, since the chemical reactions involved waste almost no energy as heat — a feat that human-made light bulbs still cannot match.
            """,
            questions: [
                VerbalItem(
                    id: "r-bio-1",
                    prompt: "What is the main topic of the passage?",
                    choices: [
                        "How deep-sea creatures produce and use their own light",
                        "How anglerfish hunt for food",
                        "Why the ocean is dark",
                        "Modern light bulb technology",
                    ],
                    correctIndex: 0
                ),
                VerbalItem(
                    id: "r-bio-2",
                    prompt: "According to the passage, why do some squid release glowing ink?",
                    choices: ["To confuse predators and escape", "To attract prey", "To communicate with other squid", "To see better"],
                    correctIndex: 0
                ),
                VerbalItem(
                    id: "r-bio-3",
                    prompt: "What does the passage suggest about bioluminescent light compared to light bulbs?",
                    choices: ["It wastes less energy as heat", "It is brighter", "It lasts longer", "It is a recent human invention"],
                    correctIndex: 0
                ),
            ]
        ),
        ReadingPassage(
            id: "r-printing-press",
            text: """
            Before the printing press, books were copied by hand, a process so slow and expensive that only wealthy institutions could own more than a handful. When Johannes Gutenberg introduced a printing press using movable metal type in the 1440s, the cost of producing a book dropped dramatically. Within decades, printing shops had spread across Europe, and the number of books in circulation grew from a few thousand to many millions. This sudden abundance of text created new pressure for ordinary people to learn to read, since written information was no longer confined to religious institutions and the nobility. Historians often point to this shift as one of the clearest examples of a technology reshaping not just how information moved, but who was expected to be able to use it.
            """,
            questions: [
                VerbalItem(
                    id: "r-print-1",
                    prompt: "What was the main effect of the printing press described in the passage?",
                    choices: [
                        "It made books cheaper and more widespread, increasing pressure to learn to read",
                        "It made religion less important",
                        "It eliminated handwritten books entirely",
                        "It was invented in ordinary people's homes",
                    ],
                    correctIndex: 0
                ),
                VerbalItem(
                    id: "r-print-2",
                    prompt: "Before the printing press, who typically owned books?",
                    choices: ["Wealthy institutions", "Ordinary farmers", "Only children", "No one"],
                    correctIndex: 0
                ),
                VerbalItem(
                    id: "r-print-3",
                    prompt: "What do historians say this shift is an example of?",
                    choices: [
                        "Technology reshaping who was expected to use information",
                        "A decline in reading",
                        "A religious movement",
                        "A change in farming",
                    ],
                    correctIndex: 0
                ),
            ]
        ),
    ]
}
