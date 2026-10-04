import SwiftUI
import UIKit

// Per-reminder on/off and time. Turning one on asks for system permission the first time (with the
// reason already clear from this screen); if permission was refused, say so and link to iOS Settings
// instead of leaving a toggle that silently does nothing.
struct NotificationsSettingsView: View {
    @EnvironmentObject private var reminders: ReminderStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if reminders.authorizationStatus == .denied {
                    deniedBanner
                }

                ForEach(ReminderKind.allCases) { kind in
                    reminderCard(kind)
                }

                HStack(spacing: 12) {
                    Image(systemName: "timer")
                        .font(.system(size: 17))
                        .foregroundStyle(AppTheme.accentGreen)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Focus session alerts")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Always on when notifications are allowed \u{2014} you\u{2019}re told the moment a focus session ends.")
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
        .task { await reminders.refreshAuthorizationStatus() }
        .onChange(of: scenePhase) { _, phase in
            // Coming back from iOS Settings: pick up a permission change.
            if phase == .active { Task { await reminders.refreshAuthorizationStatus() } }
        }
    }

    private func reminderCard(_ kind: ReminderKind) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { reminders.isEnabled(kind) },
                set: { newValue in Task { await reminders.setEnabled(newValue, for: kind) } }
            )) {
                HStack(spacing: 12) {
                    Image(systemName: kind.iconName)
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(AppTheme.accentGreen)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(kind.title)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(kind.detail)
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
            .tint(AppTheme.accentGreen)

            if reminders.isEnabled(kind) {
                HStack {
                    Text("Time")
                        .font(.appBody)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    DatePicker("", selection: Binding(
                        get: { reminders.time(for: kind) },
                        set: { newValue in Task { await reminders.setTime(newValue, for: kind) } }
                    ), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(AppTheme.accentGreen)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .animation(.easeInOut(duration: 0.2), value: reminders.isEnabled(kind))
    }

    private var deniedBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notifications are off for Rethink")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Reminders can\u{2019}t be delivered until you allow notifications in iOS Settings.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.statLabel)
            .foregroundStyle(AppTheme.accentGreen)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(greenTinted: true)
    }
}

#Preview {
    NavigationStack {
        NotificationsSettingsView()
            .environmentObject(ReminderStore())
    }
}
