import SwiftUI

// The main Journal screen — a browsable list across all entries (not just today's), with
// category filter pills and a "+ New Entry" entry point. Replaces the old single fixed-3-field
// daily form; multiple entries per day are now normal. Pushed from ThinkView (its own
// NavigationStack), not its own sheet root, so no NavigationStack of its own here.
struct JournalView: View {
    @EnvironmentObject private var journalStore: JournalStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategory: JournalCategory?
    @State private var showingCompose = false
    @State private var selectedEntry: JournalEntry?

    private var filteredEntries: [JournalEntry] {
        journalStore.entries(in: selectedCategory)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Journal")
                    .font(.screenTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Your thoughts. Your growth.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Button {
                showingCompose = true
            } label: {
                Label("New Entry", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppTheme.accentGreen, lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)

            categoryPicker

            if filteredEntries.isEmpty {
                Spacer(minLength: 0)
                emptyState
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(filteredEntries) { entry in
                            entryRow(entry)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .sheet(isPresented: $showingCompose) { JournalComposeView() }
        .navigationDestination(item: $selectedEntry) { entry in
            JournalEntryDetailView(entry: entry)
        }
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                categoryChip(title: "All", isSelected: selectedCategory == nil) { selectedCategory = nil }
                ForEach(JournalCategory.allCases) { category in
                    categoryChip(title: category.rawValue, isSelected: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
        }
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.statLabel)
                .foregroundStyle(isSelected ? AppTheme.onAccentGreen : AppTheme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? AppTheme.accentGreen : AppTheme.surfaceElevated)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func entryRow(_ entry: JournalEntry) -> some View {
        Button {
            selectedEntry = entry
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(entry.createdAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary)
                Text(entry.body)
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }

    // Centered in the space between the category pills and the bottom of the screen (not just
    // offset a fixed amount from the pills) — the VStack's own maxHeight: .infinity frame plus
    // these two Spacers do that regardless of device height.
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 28))
                .foregroundStyle(AppTheme.textTertiary)
            Text(selectedCategory == nil ? "No entries yet" : "No \(selectedCategory!.rawValue.lowercased()) yet")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Tap New Entry to write your first one.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    NavigationStack {
        JournalView()
            .environmentObject(JournalStore())
    }
}
