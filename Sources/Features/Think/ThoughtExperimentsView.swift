import SwiftUI

// No right answer, no scoring — a prompt to sit with and optionally jot a reaction to. Journal-
// adjacent in spirit but deliberately not written into JournalStore: these aren't about today's
// AI use, and mixing them in would dilute what the journal is actually tracking.
struct ThoughtExperimentsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected: ThoughtExperiment?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(ThoughtExperimentBank.all) { experiment in
                    Button {
                        selected = experiment
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 36, height: 36)
                            Text(experiment.title)
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Thought Experiments")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .navigationDestination(item: $selected) { experiment in
            ThoughtExperimentDetailView(experiment: experiment)
        }
    }
}

private struct ThoughtExperimentDetailView: View {
    let experiment: ThoughtExperiment
    @Environment(\.dismiss) private var dismiss
    @State private var reaction = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(experiment.title)
                        .font(.screenTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(experiment.prompt)
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Your reaction (optional)")
                        .font(.statLabel)
                        .foregroundStyle(AppTheme.textSecondary)
                    TextEditor(text: $reaction)
                        .frame(height: 120)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .background(AppTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(.appBody)
                        .focused($fieldFocused)
                    Text("Nothing here is saved — it's just a place to think out loud.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .onTapGesture { fieldFocused = false }
    }
}

#Preview {
    NavigationStack {
        ThoughtExperimentsView()
    }
}
