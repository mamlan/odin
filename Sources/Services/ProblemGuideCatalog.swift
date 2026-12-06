import Foundation

// The words of the Think First guide (see ProblemGuide for how a path is put together). To add a
// situation, add a `focus` under its topic; ProblemGuideTests checks the whole tree stays complete.

private func step(_ title: String, _ prompt: String, _ placeholder: String, hint: String? = nil) -> GuideStep {
    GuideStep(title: title, prompt: prompt, placeholder: placeholder, hint: hint)
}

private func focus(_ id: String, _ label: String, _ title: String, _ prompt: String, _ placeholder: String, hint: String) -> GuideFocus {
    GuideFocus(id: id, label: label, step: step(title, prompt, placeholder, hint: hint))
}

private func topic(
    _ id: String, _ label: String, _ detail: String,
    opener: GuideStep, focuses: [GuideFocus], attempt: GuideStep, request: String
) -> GuideTopic {
    GuideTopic(id: id, label: label, detail: detail, opener: opener, focuses: focuses, attempt: attempt, request: request)
}

enum ProblemGuideCatalog {
    static let categories: [GuideCategory] = [coding, writing, reading, math, learning, planning, ideas, other]

    // MARK: Coding

    private static let coding = GuideCategory(
        id: "coding", label: "Coding", detail: "Bugs, features, code you\u{2019}re reading",
        icon: "chevron.left.forwardslash.chevron.right", skill: .programming,
        topics: [
            topic("debug", "Debug", "Something isn\u{2019}t working",
                opener: step("Expected versus actual", "What should happen, and what happens instead?", "It should save the form, but nothing happens when I tap"),
                focuses: [
                    focus("error", "Error or crash", "Read the error closely", "Copy the key line of the error. What is it saying, in your words, and which line of your code does it point to?", "\u{201C}Index out of range\u{201D} on line 42, so the list is shorter than I think",
                          hint: "Find the first line in the trace that is your own code, not a library. Search that line for the value that could be missing."),
                    focus("wrong", "Wrong result", "Find where it goes wrong", "Pick a point halfway through. Print or inspect the value there. Is it already wrong?", "The total is right before the discount, wrong after it",
                          hint: "Halve the code each time: check the middle, then the half that holds the bad value."),
                    focus("flaky", "Works only sometimes", "Spot the difference", "What is different between a run that works and one that fails? Think about timing, order and data.", "It fails only on first launch, before the data has loaded",
                          hint: "Look for two things happening at once, leftover state from a previous run, and empty or unusually large input."),
                ],
                attempt: step("Your hypothesis", "What do you think is causing it, and what one change would test that?", "The request returns late, so I\u{2019}ll log when each part runs"),
                request: "Please don\u{2019}t rewrite my code. Tell me where my reasoning goes wrong and give me one thing to check."),
            topic("build", "Build something", "A new feature or script",
                opener: step("Define done", "What should it do? Give one example input and the output you expect.", "Given a list of orders, return the total per customer"),
                focuses: [
                    focus("start", "Don\u{2019}t know where to start", "Shrink the first step", "What is the smallest version you could run in ten minutes, even with fake data?", "Hard-code two orders and just print one total",
                          hint: "Skip errors, design and edge cases for now. Get one example working end to end."),
                    focus("approach", "Unsure of the approach", "Compare two ways", "Describe two ways to build it. What does each make easy, and what does each make hard?", "A loop is clear but slow; a dictionary is faster to look up",
                          hint: "Ask which is easier to change if the requirement shifts. If both work, take the simpler one."),
                    focus("stuck", "Stuck partway", "Name the missing piece", "Which part works, and what is the exact next thing you can\u{2019}t do?", "I can read the file but can\u{2019}t group rows by date",
                          hint: "Write the stuck part as a tiny function: what goes in, what comes out?"),
                ],
                attempt: step("Write the plan", "List the steps in plain words, as comments you could code under.", "1. Read orders 2. Group by customer 3. Add up each group"),
                request: "Please don\u{2019}t write the whole thing. Check my plan and give me a hint for the step I\u{2019}m least sure about."),
            topic("review", "Review code", "Check code before it ships",
                opener: step("Explain the change", "In two sentences, what does this code do and why?", "It caches user settings so we stop reloading them"),
                focuses: [
                    focus("correct", "Is it correct?", "Try to break it", "Name three inputs that could break it. What happens with each?", "Empty list, a missing name, two saves at once",
                          hint: "Try nothing, one item, a huge amount, a duplicate, and the network failing halfway."),
                    focus("clean", "Is it clear?", "Read it as a stranger", "Which name or section would confuse someone in six months?", "\u{201C}data2\u{201D} and the nested ifs in the save function",
                          hint: "If you need a comment to explain a line, try a better name or a small function first."),
                    focus("safe", "Is it safe and fast?", "Find the risk", "Where does outside input enter, and what grows as the data grows?", "The search box goes into the query, and we loop twice",
                          hint: "Check input that reaches a database, file or page, secrets in logs, and a loop inside a loop."),
                ],
                attempt: step("Your verdict", "What would you change first, and why that one?", "Handle the empty list, because it would crash"),
                request: "Here is my own review. What did I miss? Point to the area without fixing it for me."),
            topic("understand", "Understand code", "Make sense of existing code",
                opener: step("What you\u{2019}re looking at", "Which code is it, and what do you need to be able to do after reading it?", "The login service; I need to add a second sign-in method"),
                focuses: [
                    focus("flow", "Follow the flow", "Trace one path", "Start at the entry point and follow one real action. What calls what?", "Button tap calls signIn, which calls the API, then saves a token",
                          hint: "Follow a single example all the way through before looking at other branches."),
                    focus("line", "A confusing part", "Take it apart", "Pick the confusing lines. What do you understand, and which exact symbol or call don\u{2019}t you?", "I get the loop but not what \u{201C}reduce\u{201D} returns",
                          hint: "Run it with a tiny input, or check the official documentation for just that one call."),
                    focus("why", "Why it\u{2019}s written so", "Guess the reason", "What problem might the author have been solving? What breaks if you remove it?", "The delay probably waits for the screen to appear",
                          hint: "Check the commit history, tests and comments nearby. They often say why."),
                ],
                attempt: step("Teach it back", "Explain how it works in your own words, as if to a teammate.", "It checks the saved token first and only asks again if expired"),
                request: "Here is my explanation. Correct what\u{2019}s wrong and ask me one question that tests the rest."),
            topic("design", "Design a system", "Structure and trade-offs",
                opener: step("Requirements", "What must it handle? Give rough numbers and the one thing that can\u{2019}t fail.", "About 500 users, and messages must never be lost"),
                focuses: [
                    focus("data", "Data model", "Name the things", "List the main objects and how they connect. Which changes most often?", "Users have many projects; tasks change constantly",
                          hint: "Write the three queries you\u{2019}ll run most. Shape the data to make those easy."),
                    focus("parts", "Splitting into parts", "Draw the boundaries", "Name each part and the one job it has. What passes between them?", "The app asks a sync layer; the sync layer talks to storage",
                          hint: "Things that change for the same reason belong together."),
                    focus("tradeoff", "Choosing a tool", "Set the criteria", "Which two or three things matter most? Score your options against them.", "Cost and ease of setup matter more than speed here",
                          hint: "Decide the criteria before comparing, so a favourite doesn\u{2019}t pick them."),
                ],
                attempt: step("Your design", "Which design would you pick today, and what is its biggest weakness?", "One database; the weakness is it gets slow with large reports"),
                request: "Challenge my design. Ask me about the weakest point instead of proposing a new one."),
        ])

    // MARK: Writing

    private static let writing = GuideCategory(
        id: "writing", label: "Writing", detail: "Essays, emails, edits, summaries",
        icon: "pencil.line", skill: .writing,
        topics: [
            topic("draft", "Start a draft", "Facing a blank page",
                opener: step("Reader and goal", "Who is it for, and what should they think or do after reading?", "My manager should approve two more weeks"),
                focuses: [
                    focus("main", "No main point yet", "Say it out loud", "Finish this: \u{201C}The one thing I want you to know is\u{2026}\u{201D}", "We should delay launch because testing isn\u{2019}t done",
                          hint: "If you can\u{2019}t finish it, write three messy sentences about the topic and circle the strongest."),
                    focus("order", "Ideas but no order", "Dump and sort", "List every point you have, then number the three that matter most.", "1. Bugs remain 2. Cost of a bad launch 3. New date",
                          hint: "Lead with what your reader cares about most, not with how you got there."),
                    focus("open", "Can\u{2019}t write the opening", "Skip the opening", "Write the middle paragraph you know best, badly. What does it say?", "Testing found twelve problems, four of them serious",
                          hint: "Openings are easier to write last, once you know what you said."),
                ],
                attempt: step("First version", "Write the first two or three sentences. Rough is fine.", "I\u{2019}m asking to move the launch by two weeks. Testing found\u{2026}"),
                request: "Here is my start. Don\u{2019}t rewrite it. Tell me what a reader would still be asking."),
            topic("revise", "Improve a draft", "You have words already",
                opener: step("What\u{2019}s bothering you", "What is this piece meant to do, and where does it fall short?", "It should persuade, but it reads like a list"),
                focuses: [
                    focus("long", "Too long", "Cut with a rule", "Which sentence or paragraph would the reader not miss? Why is it there?", "The history section; I added it to show effort",
                          hint: "Try cutting your first paragraph. Often the piece really starts at the second."),
                    focus("unclear", "Unclear", "Say it plainly", "Take the foggiest sentence and say what you mean as you would to a friend.", "What I mean is: the tool saves us a day a week",
                          hint: "Put who did what at the front of the sentence, and swap abstract nouns for verbs."),
                    focus("tone", "Wrong tone", "Name the tone", "How should the reader feel? Quote one line that works against that.", "Respected, but \u{201C}as I already said\u{201D} sounds annoyed",
                          hint: "Read it aloud as if it had been sent to you."),
                ],
                attempt: step("Rewrite one part", "Rewrite your weakest sentence or paragraph yourself.", "This change saves each of us about a day a week."),
                request: "Compare my rewrite with what I was aiming for and name one pattern I should fix. Don\u{2019}t rewrite it."),
            topic("summarize", "Summarize", "Make something shorter",
                opener: step("Purpose", "What are you summarizing, and what will the reader use the summary for?", "A 10-page report; my team needs to decide whether to act"),
                focuses: [
                    focus("main", "Finding the main idea", "Close it and recall", "Without looking, what are the two or three things you remember?", "Sales fell, mostly in one region, due to late stock",
                          hint: "Read the introduction, headings and conclusion, then try again from memory."),
                    focus("keep", "What to leave out", "Test each point", "Which points would change the reader\u{2019}s decision? Which only support them?", "The delay matters; the monthly breakdown only supports it",
                          hint: "If removing a point changes nothing the reader does, it can go."),
                    focus("short", "Getting it short", "One sentence first", "Squeeze it into a single sentence of under 25 words.", "Late stock caused most of the sales drop, so fix ordering first",
                          hint: "Cut examples and qualifiers first. Add back only what the sentence can\u{2019}t stand without."),
                ],
                attempt: step("Your summary", "Write the summary in your own words.", "Sales dropped because stock arrived late in the north\u{2026}"),
                request: "Check my summary against the source I paste. Tell me what\u{2019}s missing or distorted, without writing a new one."),
            topic("message", "Email or message", "Something you need to send",
                opener: step("The situation", "Who is it to, what happened, and what do you want next?", "A client missed payment; I want it by Friday"),
                focuses: [
                    focus("ask", "Asking for something", "Make the ask clear", "What exactly are you asking, by when, and why should they say yes?", "Approve the budget by Tuesday so we keep the price",
                          hint: "Put the request in the first two lines and make saying yes easy."),
                    focus("hard", "A difficult message", "Facts, then feelings", "What are the plain facts, and what do you want this relationship to be afterward?", "The deadline was missed twice; I still want to work together",
                          hint: "Describe what happened, not what kind of person they are."),
                    focus("reply", "Replying", "Read what they need", "What are they really asking or worried about? What is your answer?", "They\u{2019}re worried about cost; the total won\u{2019}t change",
                          hint: "Answer their question first, then add yours."),
                ],
                attempt: step("Write it", "Write the message as you would send it, even if rough.", "Hi Sam, the invoice from the 3rd is still open\u{2026}"),
                request: "Tell me how the recipient might misread my message. Suggest what to change, but let me rewrite it."),
        ])

    // MARK: Reading and research

    private static let reading = GuideCategory(
        id: "reading", label: "Reading and research", detail: "Hard texts, questions, claims",
        icon: "book", skill: .research,
        topics: [
            topic("passage", "Understand a text", "Something hard to follow",
                opener: step("What you\u{2019}re reading", "What is it, and why are you reading it?", "A chapter on inflation, for tomorrow\u{2019}s class"),
                focuses: [
                    focus("words", "Unfamiliar terms", "Guess from context", "Pick the key term. What do you think it means from the sentences around it?", "\u{201C}Liquidity\u{201D} seems to mean how easily you can spend it",
                          hint: "Look up only that term, then reread the paragraph before going on."),
                    focus("argument", "Can\u{2019}t follow the argument", "Find claim and support", "What is the author claiming, and what reason do they give?", "Rates should rise, because spending is outpacing supply",
                          hint: "Look for words like because, therefore and however. They show the joints."),
                    focus("dense", "Too dense", "One paragraph at a time", "Reread one paragraph and say it in a single plain sentence.", "Prices rise when money grows faster than goods",
                          hint: "Cover the text before writing your sentence, so you aren\u{2019}t copying."),
                ],
                attempt: step("In your words", "Explain the main idea as if to someone who hasn\u{2019}t read it.", "The author thinks too much spending is pushing prices up\u{2026}"),
                request: "Here is my understanding. Tell me which part is off and ask me a question that would help me fix it."),
            topic("research", "Research a question", "Finding information",
                opener: step("Sharpen the question", "What exactly do you want to know? Make it specific enough to answer.", "Does sleeping under six hours hurt test scores in students?"),
                focuses: [
                    focus("start", "Where to look", "Name good sources", "Who would know this first-hand? Where would they publish it?", "Sleep researchers, in journals or a health agency",
                          hint: "Start with an official body or a review article, then follow its references."),
                    focus("much", "Too many results", "Narrow the search", "Which time, place or group do you actually care about?", "University students, studies from the last ten years",
                          hint: "Add one limiting word at a time, and open sources before judging them by title."),
                    focus("conflict", "Sources disagree", "Compare them", "What does each one claim, and how do their methods differ?", "One surveyed 80 people; the other tracked 3,000 for a year",
                          hint: "Weigh size, who paid, how recent it is, and whether it measured what you care about."),
                ],
                attempt: step("Current answer", "From what you know so far, what is your answer and how sure are you?", "Probably yes, but I\u{2019}ve only seen survey data"),
                request: "Point me to the kinds of sources that would test my answer, and say what would change it."),
            topic("claim", "Check a claim", "Is this true?",
                opener: step("State the claim", "Write the claim exactly. Where did you see it?", "\u{201C}Coffee stunts your growth\u{201D}, in a video"),
                focuses: [
                    focus("source", "Who is saying it", "Check the source", "Who made the claim, and what do they gain if you believe it?", "A channel selling a coffee substitute",
                          hint: "Leave the page and see what others say about the source."),
                    focus("evidence", "The evidence", "Ask for proof", "What evidence is offered? Would it convince you if it said the opposite?", "One story about one person",
                          hint: "Separate an anecdote, a link between two things, and a tested cause."),
                    focus("numbers", "The numbers", "Check the figures", "Compared to what? What are the actual counts behind the percentage?", "\u{201C}Doubled\u{201D} could mean from 1 case to 2",
                          hint: "Look for the starting number, the sample size and the time period."),
                ],
                attempt: step("Your judgement", "True, false or unclear? What is your best reason?", "Unclear to false: no study is cited at all"),
                request: "Show me what evidence would settle this, and where my reasoning is weak. Let me decide."),
            topic("notes", "Take notes", "Keep what you learned",
                opener: step("The material", "What did you just read or watch, and what do you need it for?", "A lecture on cells, for the exam"),
                focuses: [
                    focus("what", "What to write down", "Recall first", "Before rereading, what three ideas stuck?", "Cells divide, DNA is copied first, errors get checked",
                          hint: "Write what surprised you or what you couldn\u{2019}t have guessed."),
                    focus("connect", "Connecting ideas", "Link them", "How does one new idea connect to something you already knew?", "Error checking is like proofreading before printing",
                          hint: "Ask \u{201C}what causes this?\u{201D} and \u{201C}what does this change?\u{201D}"),
                    focus("review", "Making them useful", "Turn notes into questions", "Write two questions your notes should answer.", "Why must DNA be copied before a cell divides?",
                          hint: "Questions you can test yourself with beat highlighted sentences."),
                ],
                attempt: step("Your notes", "Write the key points in your own words.", "Before dividing, a cell copies its DNA and checks it\u{2026}"),
                request: "Quiz me on these notes and point out gaps. Don\u{2019}t rewrite them."),
        ])

    // MARK: Math and data

    private static let math = GuideCategory(
        id: "math", label: "Math and data", detail: "Problems, checks, numbers",
        icon: "function", skill: .math,
        topics: [
            topic("solve", "Solve a problem", "Work something out",
                opener: step("Known and unknown", "What are you given, and what must you find?", "Given speed and time, find the distance"),
                focuses: [
                    focus("method", "Which method", "Recall a cousin", "Which problem you\u{2019}ve solved looks like this one? What did you use?", "Like the train question: multiply rate by time",
                          hint: "Match the unknown: what formulas or ideas produce that kind of thing?"),
                    focus("word", "Word problem", "Draw it", "Describe a sketch or table of it. Which quantities relate?", "Two trains on one line, closing the gap at their combined speed",
                          hint: "Give each unknown a letter and write one sentence of the problem as one equation."),
                    focus("midway", "Stuck midway", "Check the last good line", "What is the last line you trust, and what were you trying to do next?", "2x + 6 = 14 is right; I need x alone",
                          hint: "Try small numbers or a simpler version, then see which step carries over."),
                ],
                attempt: step("Estimate and try", "Roughly what answer do you expect? Show your next step.", "Around 150 km; next I multiply 60 by 2.5"),
                request: "Don\u{2019}t give the answer. Give one hint for my next step and tell me if my method is sound."),
            topic("check", "Check my answer", "See if it\u{2019}s right",
                opener: step("Your answer", "State the question and the answer you got.", "Solve 3x = 18; I got x = 6"),
                focuses: [
                    focus("sense", "Does it make sense?", "Sanity check", "Is the size, sign and unit what you\u{2019}d expect? Why?", "Positive and under 18, which fits",
                          hint: "Round the numbers and redo it in your head."),
                    focus("verify", "Verify it", "Test it another way", "Put the answer back in, or solve it a second way. What happens?", "3 times 6 is 18, so it holds",
                          hint: "A different method rarely makes the same mistake."),
                    focus("wrong", "I know it\u{2019}s wrong", "Hunt the slip", "Go line by line. Where is the first step you can\u{2019}t justify?", "I dropped the minus sign on line three",
                          hint: "Usual suspects: signs, brackets, units and copying a number wrong."),
                ],
                attempt: step("Confidence", "What is your final answer, and how would you convince someone?", "x = 6, because substituting it gives 18"),
                request: "Check my reasoning, not just the number. Tell me the first doubtful line, without correcting it."),
            topic("data", "Make sense of data", "Spreadsheets, charts, results",
                opener: step("The question", "What are you trying to find out from this data?", "Whether sign-ups rose after the new page"),
                focuses: [
                    focus("clean", "Messy data", "Look before computing", "What\u{2019}s missing, duplicated or odd in ten random rows?", "Some dates are blank and two rows repeat",
                          hint: "Sort each column and look at the top and bottom values."),
                    focus("which", "What to calculate", "Pick the comparison", "What two things must you compare, and what would count as a real difference?", "Weekly sign-ups four weeks before and after",
                          hint: "Decide this before seeing the totals."),
                    focus("meaning", "What it means", "List explanations", "What could explain the pattern besides your favourite reason?", "A holiday fell in the second period",
                          hint: "Ask what else changed at the same time."),
                ],
                attempt: step("Your reading", "What do you conclude so far, and what would make you doubt it?", "Sign-ups rose, unless the holiday explains it"),
                request: "Challenge my conclusion. Suggest one check I could run myself."),
        ])

    // MARK: Learning

    private static let learning = GuideCategory(
        id: "learning", label: "Learning something", detail: "Concepts, studying, practice",
        icon: "graduationcap", skill: .research,
        topics: [
            topic("concept", "Understand a concept", "It hasn\u{2019}t clicked yet",
                opener: step("What you know", "Which concept, and what do you already understand about it?", "Recursion: I know a function calls itself"),
                focuses: [
                    focus("what", "What it is", "Define it badly", "Give your own definition, even if shaky. Which word are you unsure of?", "Solving a problem using smaller copies; unsure about the stopping part",
                          hint: "Find one example and one thing that looks similar but isn\u{2019}t it."),
                    focus("why", "Why it matters", "Imagine life without it", "What problem would be harder if this didn\u{2019}t exist?", "Searching folders inside folders would need endless loops",
                          hint: "Ask who first needed it and for what."),
                    focus("use", "How to use it", "Work one example", "Walk through the smallest example by hand. Where do you lose the thread?", "Adding 1 to 3: I lose it when the calls return",
                          hint: "Write each step on its own line, including what is still waiting."),
                ],
                attempt: step("Explain it simply", "Explain it to a twelve-year-old.", "It\u{2019}s like opening boxes inside boxes until one is empty"),
                request: "Here is my explanation. Find the gap and ask me questions until I fill it. Don\u{2019}t lecture."),
            topic("study", "Prepare for a test", "Remember and apply",
                opener: step("The target", "What will be tested, when, and which part worries you?", "Biology on Monday; I mix up the two kinds of cell division"),
                focuses: [
                    focus("remember", "Remembering facts", "Close the book", "Write everything you recall on this topic. What came out blank?", "I remember the stages but not their order",
                          hint: "Testing yourself beats rereading. Check, then try the blanks again later."),
                    focus("apply", "Applying them", "Invent a question", "Write a question the examiner might ask, then start answering.", "What happens if a cell skips copying its DNA?",
                          hint: "Change one condition in an example you know and predict the result."),
                    focus("plan", "Not enough time", "Choose what counts", "Which topics are likely, and which are weakest? Pick two.", "Cell division and genetics",
                          hint: "Study in short blocks over several days and start with the weak and likely."),
                ],
                attempt: step("Test yourself", "Answer your hardest question without looking.", "Mitosis makes two identical cells; meiosis makes four\u{2026}"),
                request: "Quiz me one question at a time and wait for my answer before correcting me."),
            topic("skill", "Practise a skill", "Get better at doing it",
                opener: step("The skill", "What skill, and what did your last attempt look like?", "Public speaking: I rushed and lost my place"),
                focuses: [
                    focus("weak", "Finding the weak spot", "Pick one thing", "What single part, if fixed, would help most?", "Pausing between points",
                          hint: "Watch or reread your last attempt and mark where it first slipped."),
                    focus("drill", "How to practise", "Design a drill", "What five-minute exercise targets that part?", "Say one point, count two, say the next",
                          hint: "Make it slightly hard and give yourself immediate feedback."),
                    focus("motivation", "Keeping going", "Lower the bar", "What is a version so small you\u{2019}d do it today?", "Record one minute of speaking tonight",
                          hint: "Tie it to something you already do each day."),
                ],
                attempt: step("Your next rep", "Describe exactly what you\u{2019}ll try now and how you\u{2019}ll judge it.", "One minute, and I pass if I pause three times"),
                request: "Give me feedback on my practice plan and one harder version for later."),
        ])

    // MARK: Planning and decisions

    private static let planning = GuideCategory(
        id: "planning", label: "Planning and decisions", detail: "Choices, projects, priorities",
        icon: "map", skill: .planning,
        topics: [
            topic("decide", "Make a decision", "Choosing between options",
                opener: step("The choice", "What are you deciding, and by when?", "Whether to take the internship, by Friday"),
                focuses: [
                    focus("options", "Weighing options", "What matters", "Name your top two priorities. How does each option do on them?", "Learning and money: A teaches more, B pays more",
                          hint: "Add a third option, including doing nothing for now."),
                    focus("unsure", "Missing information", "Name the unknown", "What single fact would most change your mind? How could you get it?", "Who I\u{2019}d work with; I can ask to meet them",
                          hint: "If no fact would change your mind, you may have already decided."),
                    focus("fear", "Afraid of getting it wrong", "Face the downside", "What is the worst realistic result, and could you undo it?", "I dislike it and leave after the summer",
                          hint: "Reversible choices deserve less time than permanent ones."),
                ],
                attempt: step("Lean", "Which way are you leaning, and what would your future self ask you?", "Option A, if I can afford the lower pay"),
                request: "Don\u{2019}t decide for me. Ask me the questions that would expose a weak reason."),
            topic("project", "Plan a project", "Something with several steps",
                opener: step("The outcome", "What does finished look like, and when is it due?", "A working portfolio site by the end of the month"),
                focuses: [
                    focus("break", "Breaking it down", "List the pieces", "Write the main pieces, then the first action for one of them.", "Content, design, hosting; first: pick three projects to show",
                          hint: "A good first action starts with a verb and takes under an hour."),
                    focus("risk", "What could go wrong", "Imagine it failed", "It\u{2019}s the due date and you missed it. What most likely happened?", "I spent all my time on design",
                          hint: "Schedule the riskiest or least known piece first."),
                    focus("time", "Fitting it in", "Estimate honestly", "How many hours will it take, and when this week are they?", "About ten; two evenings and Saturday morning",
                          hint: "Double your first guess for anything you haven\u{2019}t done before."),
                ],
                attempt: step("Your plan", "Write your next three actions with a day for each.", "Mon pick projects, Wed write text, Sat build the page"),
                request: "Review my plan for missing steps and unrealistic estimates. Let me do the replanning."),
            topic("priority", "Prioritize", "Too much to do",
                opener: step("The pile", "List what\u{2019}s competing for you right now.", "Essay, job application, laundry, two emails"),
                focuses: [
                    focus("urgent", "Everything feels urgent", "Sort it", "Which has a real deadline, and which only feels pressing?", "The application closes tomorrow; the essay is next week",
                          hint: "Ask what actually happens if each one waits two days."),
                    focus("start", "Can\u{2019}t get started", "Make it tiny", "Pick one item. What could you do in five minutes?", "Open the application and fill in my details",
                          hint: "Starting is the hard part. Decide only the first five minutes."),
                    focus("drop", "Need to cut something", "Choose what to drop", "What could be dropped, delayed or done less well?", "Laundry waits; the emails get two lines each",
                          hint: "Saying when you\u{2019}ll do it, or that you won\u{2019}t, frees attention."),
                ],
                attempt: step("Your order", "Write the order you\u{2019}ll do things in, and why the first is first.", "Application first because it closes soonest"),
                request: "Question my ordering if something looks risky. Don\u{2019}t build the schedule for me."),
        ])

    // MARK: Ideas

    private static let ideas = GuideCategory(
        id: "ideas", label: "Ideas and creativity", detail: "Brainstorming and creative blocks",
        icon: "lightbulb", skill: nil,
        topics: [
            topic("brainstorm", "Brainstorm", "Need fresh ideas",
                opener: step("The brief", "What do you need ideas for, and what are the limits?", "A birthday gift under $30 for a friend who cooks"),
                focuses: [
                    focus("none", "No ideas yet", "Ten bad ones", "List as many as you can, bad ones welcome. Aim for at least five.", "Spice set, apron, recipe journal, class, herb pot",
                          hint: "Change the angle: cheaper, stranger, an experience instead of an object."),
                    focus("same", "All sound the same", "Break a rule", "Which assumption are all your ideas making? Drop it.", "I assumed it must be a thing I buy",
                          hint: "Borrow from another field: how would a chef, a child or a game designer do it?"),
                    focus("pick", "Too many to choose", "Set a test", "What one test should the winner pass? Apply it to your top three.", "Would they use it weekly? The herb pot would",
                          hint: "Notice which one you\u{2019}d be disappointed to drop."),
                ],
                attempt: step("Your favourite", "Pick one and say how you\u{2019}d make it better.", "Herb pot, with three recipes written by me"),
                request: "Here are my ideas. Ask me questions that open new directions before suggesting any."),
            topic("create", "Unblock a creative piece", "Story, design, song, video",
                opener: step("The piece", "What are you making, and what feeling should it leave?", "A short story that feels quietly hopeful"),
                focuses: [
                    focus("next", "What happens next", "Follow the want", "What does your main character or element need right now, and what\u{2019}s in the way?", "She wants to call home but fears the answer",
                          hint: "Make the next moment harder, or reveal something."),
                    focus("flat", "It feels flat", "Get specific", "Replace one general detail with one only you would have noticed.", "Not \u{201C}old house\u{201D}: the stair that still sticks in summer",
                          hint: "Use a sense you haven\u{2019}t used yet."),
                    focus("judge", "Judging it too early", "Make it badly", "Describe the worst version on purpose. What\u{2019}s the one good thing in it?", "Too sentimental, but the phone call is real",
                          hint: "Separate making from editing: draft now, judge tomorrow."),
                ],
                attempt: step("Make a bit", "Write or describe the next small piece.", "She dials, hangs up, then dials again and waits\u{2026}"),
                request: "React to my piece as an audience would. Don\u{2019}t continue it for me."),
        ])

    // MARK: Something else

    private static let other = GuideCategory(
        id: "other", label: "Something else", detail: "Anything that doesn\u{2019}t fit above",
        icon: "ellipsis.circle", skill: nil,
        topics: [
            topic("question", "A question", "I want an answer",
                opener: step("The question", "What do you want to know, and why does it matter now?", "How long to boil eggs; guests arrive soon"),
                focuses: [
                    focus("partly", "I partly know", "Say what you know", "What do you already know, and where does it run out?", "About ten minutes, but unsure for large eggs",
                          hint: "Think of the last time this came up. What happened?"),
                    focus("new", "Completely new to me", "Reason it out", "What would be a sensible guess, and what is it based on?", "Longer than soft boiled, so over eight minutes",
                          hint: "Compare it with the closest thing you do understand."),
                    focus("quick", "A simple lookup", "Pick the source", "Is there a reliable place that answers this directly? Which?", "The packet, a cookbook or a food safety site",
                          hint: "For plain facts, the original source is often faster and safer than a summary."),
                ],
                attempt: step("Best guess", "What\u{2019}s your best answer right now?", "Probably eleven minutes for large eggs"),
                request: "Tell me whether my guess is close and what I was missing."),
            topic("task", "A task", "I need something done",
                opener: step("The task", "What needs doing, and what does a good result look like?", "A packing list for a three-day trip"),
                focuses: [
                    focus("how", "Don\u{2019}t know how", "Find the first move", "What is the very first thing someone doing this would do?", "Check the weather and the plans for each day",
                          hint: "Work backward from the finished result."),
                    focus("tedious", "Just tedious", "Do a sample", "Do the first small part yourself. What\u{2019}s the pattern?", "Day one: walking, so shoes, jacket, water",
                          hint: "If it\u{2019}s pure repetition, it\u{2019}s fair to get help. Decide what you\u{2019}ll check."),
                    focus("quality", "Want it to be good", "Set the bar", "Name two things that separate a good result from a poor one.", "Nothing forgotten, and it fits in one bag",
                          hint: "Look at one example you admire and name why."),
                ],
                attempt: step("Your version", "Sketch your own version, even if incomplete.", "Shoes, two shirts, jacket, charger\u{2026}"),
                request: "Here is my version. Suggest only what\u{2019}s missing."),
        ])
}
