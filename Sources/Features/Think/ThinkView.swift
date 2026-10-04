import SwiftUI

// The Think hub, laid out after the supplied mockup: a header with the streak, then Today's
// Journal, Reflect, Daily Challenge and a "Your thinking" stats card. The practice categories
// (Reading, Logic Games, Thought Experiments) follow underneath as Explore More.
struct ThinkView: View {
    @EnvironmentObject private var puzzleStore: PuzzleStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var router: TabRouter

    @State private var showingJournal = false
    @State private var showingDailyChallenge = false
    @State private var showingProgress = false
    @State private var showingReading = false
    @State private var showingLogicGames = false
    @State private var showingThoughtExperiments = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    journalCard
                    reflectCard
                    dailyChallengeCard
                    yourThinkingCard
                    exploreSection
                }
                .padding(16)
            }
            .screenBackground()
            // Pushed, not sheeted — a browse-style "page" should slide in from the right (and
            // back out to the right on dismiss), not slide up from the bottom like a modal form.
            .navigationDestination(isPresented: $showingJournal) { JournalView() }
            .navigationDestination(isPresented: $showingDailyChallenge) { DailyChallengeSolveView() }
            .navigationDestination(isPresented: $showingProgress) { ProgressStatsView() }
            .navigationDestination(isPresented: $showingReading) { ReadingListView() }
            .navigationDestination(isPresented: $showingLogicGames) { LogicGamesView() }
            .navigationDestination(isPresented: $showingThoughtExperiments) { ThoughtExperimentsView() }
            .onAppear { openPendingDestination() }
            .onChange(of: router.pendingThinkDestination) { _, _ in openPendingDestination() }
        }
    }

    // A tapped reminder lands here (see NotificationRouter); open what it asked for, once.
    private func openPendingDestination() {
        guard let destination = router.pendingThinkDestination else { return }
        router.pendingThinkDestination = nil
        switch destination {
        case .journal: showingJournal = true
        case .dailyChallenge: showingDailyChallenge = true
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Think")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Give your thoughts some space")
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: "flame")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(AppTheme.accentGreen)
                    Text("\(puzzleStore.streak)")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                Text("day streak")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.top, 6)
        }
    }

    // MARK: Today's Journal

    private var latestEntry: JournalEntry? {
        journalStore.sortedEntries.first
    }

    private var journalCard: some View {
        Button {
            showingJournal = true
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "book")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(AppTheme.accentGreen)
                    sectionLabel("Today's Journal")
                    Spacer()
                }

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let latestEntry {
                            Text(latestEntry.title)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                            Text(latestEntry.body)
                                .font(.system(size: 15))
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            entryMeta(latestEntry)
                                .padding(.top, 4)
                        } else {
                            Text("Start today's entry")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Reflect on what you solved today, what challenged you, and what you learned.")
                                .font(.system(size: 15))
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: 0)
                    chevron
                }

                HStack(spacing: 8) {
                    Text(latestEntry == nil ? "Start writing" : "Continue writing")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .semibold))
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppTheme.accentGreen)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(AppTheme.accentGreen.opacity(0.07))
                .overlay(Capsule().stroke(AppTheme.accentGreen.opacity(0.45), lineWidth: 1))
                .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(greenTinted: true)
        }
        .buttonStyle(.plain)
    }

    private func entryMeta(_ entry: JournalEntry) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "clock")
            Text("\(readingMinutes(entry)) min read")
            Text("\u{2022}")
            Image(systemName: "calendar")
            Text(relativeDay(entry.createdAt))
        }
        .font(.system(size: 13))
        .foregroundStyle(AppTheme.textSecondary)
    }

    private func readingMinutes(_ entry: JournalEntry) -> Int {
        let words = entry.body.split(whereSeparator: \.isWhitespace).count
        return max(1, Int((Double(words) / 200).rounded(.up)))
    }

    private func relativeDay(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    // MARK: Reflect

    private var reflectCard: some View {
        Button {
            showingJournal = true
        } label: {
            feature(
                icon: "lightbulb",
                label: "Reflect",
                title: "Look back and learn",
                detail: "Think about something you experienced, learned, or struggled with.",
                footer: { EmptyView() }
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Daily Challenge

    private var dailyChallengeCard: some View {
        Button {
            showingDailyChallenge = true
        } label: {
            feature(
                icon: "brain",
                label: "Daily Challenge",
                title: "Can you solve this without AI?",
                detail: puzzleStore.todaysPuzzle.prompt,
                detailLines: 3
            ) {
                HStack(spacing: 6) {
                    Text(puzzleStore.solvedToday ? "Solved" : "Try it")
                    Image(systemName: puzzleStore.solvedToday ? "checkmark" : "arrow.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.accentGreen)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(AppTheme.accentGreen.opacity(0.07))
                .overlay(Capsule().stroke(AppTheme.accentGreen.opacity(0.45), lineWidth: 1))
                .clipShape(Capsule())
            }
        }
        .buttonStyle(.plain)
    }

    // Shared layout for the Reflect and Daily Challenge cards: a circled icon, a spaced caps label,
    // a title, a description, an optional trailing control under it, and a chevron.
    private func feature<Footer: View>(
        icon: String,
        label: String,
        title: String,
        detail: String,
        detailLines: Int = 2,
        @ViewBuilder footer: () -> Footer
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(AppTheme.accentGreen)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.white.opacity(0.04)))
                .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 6) {
                sectionLabel(label)
                Text(title)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Text(detail)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(detailLines)
                    .multilineTextAlignment(.leading)
                footer()
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            chevron
        }
        .cardStyle()
    }

    // MARK: Your thinking

    private var averageSessionMinutes: Int {
        Int(focusSessionStore.averageSessionMinutes(forLastDays: 30).rounded())
    }

    private var yourThinkingCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                sectionLabel("Your thinking")
                Spacer()
                Button {
                    showingProgress = true
                } label: {
                    HStack(spacing: 4) {
                        Text("View all")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .font(.system(size: 14))
                    .foregroundStyle(AppTheme.accentGreen)
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .top, spacing: 0) {
                stat(icon: "flame", value: "\(puzzleStore.streak)", label: "day streak")
                divider
                stat(icon: "pencil.line", value: "\(journalStore.entries.count)", label: "journal entries")
                divider
                stat(icon: "clock", value: "\(averageSessionMinutes) min", label: "avg. thinking time")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(greenTinted: true)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(width: 1, height: 52)
    }

    private func stat(icon: String, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                Text(value)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
    }

    // MARK: Explore more

    private var exploreSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Explore more")
                .padding(.top, 6)

            exploreCard(icon: "book", title: "Reading", description: "Short passages, real questions") {
                showingReading = true
            }
            exploreCard(icon: "puzzlepiece", title: "Logic Games", description: "Practice puzzles, no pressure") {
                showingLogicGames = true
            }
            exploreCard(icon: "bubble.left.and.bubble.right", title: "Thought Experiments", description: "Questions with no easy answer") {
                showingThoughtExperiments = true
            }
        }
    }

    private func exploreCard(icon: String, title: String, description: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(description)
                        .font(.system(size: 14))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                chevron
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }

    // MARK: Pieces

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(2.4)
            .foregroundStyle(AppTheme.accentGreen)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(AppTheme.textSecondary)
    }
}

#Preview {
    ThinkView()
        .environmentObject(PuzzleStore())
        .environmentObject(XPStore())
        .environmentObject(JournalStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(TabRouter())
}
