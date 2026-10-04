import SwiftUI

struct FocusHistoryView: View {
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @Environment(\.dismiss) private var dismiss

    private var sortedHistory: [FocusSessionRecord] {
        focusSessionStore.history.sorted { $0.completedAt > $1.completedAt }
    }

    var body: some View {
        ScrollView {
            if sortedHistory.isEmpty {
                Text("No sessions yet.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
                    .padding(.top, 40)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sortedHistory.enumerated()), id: \.element.id) { index, record in
                        row(record)
                        if index < sortedHistory.count - 1 {
                            Divider().overlay(AppTheme.border).padding(.leading, 46)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
                .padding(16)
            }
        }
        .screenBackground()
        .navigationTitle("All Sessions")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func row(_ record: FocusSessionRecord) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .strokeBorder(AppTheme.accentGreen, lineWidth: 1.5)
                    .frame(width: 34, height: 34)
                Image(systemName: record.kind == .thinkFirst ? "brain.head.profile" : "timer")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(record.kind == .thinkFirst ? "Think First Session" : "Focus Timer")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(record.actualMinutes) min · \(record.completedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(AppTheme.accentGreen)
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    NavigationStack {
        FocusHistoryView()
            .environmentObject(FocusSessionStore())
    }
}
