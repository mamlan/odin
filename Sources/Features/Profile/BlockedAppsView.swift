import SwiftUI
import FamilyControls

struct BlockedAppsView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss
    @State private var showingPicker = false

    private var monitoredMinutes: Int {
        usageStore.settings.dailyMessageLimit * AppBlockingService.minutesPerMessage
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !appBlockingService.isAuthorized {
                    authorizeSection
                } else {
                    pickerSection
                    statusSection
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Blocked apps")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .familyActivityPicker(isPresented: $showingPicker, selection: $appBlockingService.selection)
        .onChange(of: appBlockingService.selection) { _, _ in
            appBlockingService.startMonitoring(dailyLimitMinutes: monitoredMinutes)
        }
    }

    private var authorizeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Screen Time access needed")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Rethink needs your permission to shield the AI apps you pick once you've used your daily budget. This uses Apple's Screen Time framework — Rethink never sees which apps you open, only whether the budget was reached.")
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)

            PrimaryButton(title: "Enable Screen Time access") {
                Task { await appBlockingService.requestAuthorization() }
            }

            if appBlockingService.authorizationStatus == .denied {
                Text("Access was denied — enable it for Rethink in Settings → Screen Time → Apps.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.accentRed)
            }
        }
        .cardStyle()
    }

    private var pickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Which apps?")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Shielded once you go over today's budget (about \(monitoredMinutes) minutes, from your daily message limit). Lifted automatically during a focus session.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            Text("Pick native apps freely. Websites (chatgpt.com, claude.ai) only show up if you've already visited them in Safari — that's an iOS limit on the picker, not this app.")
                .font(.system(size: 10))
                .foregroundStyle(AppTheme.textTertiary)

            Button {
                showingPicker = true
            } label: {
                HStack {
                    Text(appBlockingService.hasSelection ? "Change selection" : "Choose apps")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .padding(14)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .cardStyle()
    }

    private var statusSection: some View {
        HStack(spacing: 10) {
            Image(systemName: appBlockingService.isShieldActiveToday ? "shield.fill" : "shield")
                .font(.system(size: 18))
                .foregroundStyle(appBlockingService.isShieldActiveToday ? AppTheme.accentRed : AppTheme.accentGreen)
            VStack(alignment: .leading, spacing: 2) {
                Text(appBlockingService.isShieldActiveToday ? "Shielded right now" : "Not shielded")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(appBlockingService.hasSelection
                     ? "\(appBlockingService.selection.applicationTokens.count) app(s) selected"
                     : "No apps selected yet — pick some above")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
        }
        .cardStyle()
    }
}

#Preview {
    NavigationStack {
        BlockedAppsView()
            .environmentObject(UsageStore())
            .environmentObject(AppBlockingService())
    }
}
