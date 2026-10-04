import SwiftUI

struct JournalEntryDetailView: View {
    let entry: JournalEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.category.rawValue)
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.accentGreen)
                    Text(entry.title)
                        .font(.screenTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(entry.createdAt.formatted(date: .complete, time: .omitted))
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }

                Text(entry.body)
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
            }
            .padding(16)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

#Preview {
    NavigationStack {
        JournalEntryDetailView(entry: JournalEntry(
            id: UUID(), day: "2026-10-01", title: "What I learned from debugging",
            body: "Fixed a race condition in the focus timer by moving state updates onto the main actor.",
            category: .reflections, createdAt: Date()
        ))
    }
}
