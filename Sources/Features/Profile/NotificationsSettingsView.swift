import SwiftUI

struct NotificationsSettingsView: View {
    @EnvironmentObject private var profile: UserProfileStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { profile.journalReminderEnabled },
                    set: { newValue in Task { await profile.setJournalReminder(newValue) } }
                )) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Daily journal reminder")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("A nudge at 9 PM to write your entry")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.accentGreen)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.accentGreen)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Focus session alerts")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Always on — you're notified the moment a focus session ends.")
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

#Preview {
    NavigationStack {
        NotificationsSettingsView()
            .environmentObject(UserProfileStore())
    }
}
