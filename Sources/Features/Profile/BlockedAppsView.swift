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
                    guardSection
                    statusSection
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("AI Apps")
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
            Text("Odin needs your permission to ask you to think first when you open the AI apps you pick, and to block them once you've used your daily budget. This uses Apple's Screen Time framework — Odin never sees which apps you open, only whether the budget was reached.")
                .font(.appBody)
                .foregroundStyle(AppTheme.textSecondary)

            PrimaryButton(title: "Enable Screen Time access") {
                Task { await appBlockingService.requestAuthorization() }
            }

            if appBlockingService.authorizationStatus == .denied {
                Text("Access was denied — enable it for Odin in Settings → Screen Time → Apps.")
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
            Text("Opening one asks you to think it through first. Do that and it opens for about \(AIAccessGate.accessWindowMinutes) minutes. They\u{2019}re blocked outright during a focus session, and once you go over today\u{2019}s budget (about \(monitoredMinutes) minutes, from your daily message limit).")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            Text("Pick native apps freely. Websites (chatgpt.com, claude.ai) only show up if you've already visited them in Safari — that's an iOS limit on the picker, not this app.")
                .scaledFont(size: 10)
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

    // The person's own switch. Off means the apps open freely until the budget or a session says otherwise.
    private var guardSection: some View {
        Toggle(isOn: $appBlockingService.guardEnabled) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Think first when I open them")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Each time you open one of these apps, Odin asks what you\u{2019}ve tried before it opens.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .tint(AppTheme.accentGreen)
        .cardStyle()
    }

    private var statusTitle: String {
        switch appBlockingService.shieldReason {
        case .focusSession: return "Blocked \u{2014} focus session"
        case .budgetUsedUp: return "Blocked \u{2014} today\u{2019}s budget is used"
        case .scheduledFocus: return "Blocked \u{2014} AI-free period"
        case .guarded: return "Guarded \u{2014} think first to open"
        case nil:
            if let end = appBlockingService.accessWindowEnd {
                return "Open until \(end.formatted(date: .omitted, time: .shortened))"
            }
            return "Open"
        }
    }

    private var statusSection: some View {
        HStack(spacing: 10) {
            Image(systemName: appBlockingService.isShieldUp ? "shield.fill" : "shield")
                .font(.system(size: 18))
                .foregroundStyle(appBlockingService.isShieldUp ? AppTheme.accentGreen : AppTheme.accentYellow)
            VStack(alignment: .leading, spacing: 2) {
                Text(statusTitle)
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
