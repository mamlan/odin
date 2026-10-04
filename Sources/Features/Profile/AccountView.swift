import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var profile: UserProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingResetConfirmation = false
    @State private var showingDemoDataConfirmation = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                nameRow

                if let motivation = profile.primaryMotivation {
                    infoRow(icon: motivation.iconName, title: "Goal", value: motivation.rawValue)
                }
                thinkingGoalRow
                if !profile.focusCategories.isEmpty {
                    infoRow(
                        icon: "square.grid.2x2",
                        title: "Focus areas",
                        value: profile.focusCategories.map(\.rawValue).sorted().joined(separator: ", ")
                    )
                }
                infoRow(icon: "flame.fill", title: "Current streak", value: "\(usageStore.streak) day\(usageStore.streak == 1 ? "" : "s")")

                #if DEBUG
                Button {
                    showingDemoDataConfirmation = true
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.accentGreenDim)
                                .frame(width: 36, height: 36)
                            Image(systemName: "sparkles")
                                .font(.system(size: 15))
                                .foregroundStyle(AppTheme.accentGreen)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Load demo data")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Fill the app with sample history to see how it looks")
                                .font(.appCaption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                #endif

                Button {
                    showingResetConfirmation = true
                } label: {
                    Text("Reset progress")
                        .font(.headline)
                        .foregroundStyle(AppTheme.accentRed)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .confirmationDialog(
            "Reset all progress?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset", role: .destructive) {
                usageStore.resetAllProgress()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears your streak, usage history and today\u{2019}s count. Your journal, XP and settings stay as they are.")
        }
        #if DEBUG
        .confirmationDialog(
            "Load demo data?",
            isPresented: $showingDemoDataConfirmation,
            titleVisibility: .visible
        ) {
            Button("Load demo data") {
                DemoDataSeeder.seed(
                    usageStore: usageStore,
                    activityStore: activityStore,
                    focusSessionStore: focusSessionStore,
                    xpStore: xpStore,
                    journalStore: journalStore,
                    assessmentStore: assessmentStore,
                    profile: profile
                )
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces your current streak, history, and XP with sample data. This can't be undone — use Reset progress afterward to start fresh.")
        }
        #endif
    }

    private var nameRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Name")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Your name", text: $profile.name)
                .textFieldStyle(.plain)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var thinkingGoalRow: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 36, height: 36)
                Image(systemName: "timer")
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Daily thinking goal")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text(Self.goalLabel(profile.dailyThinkingGoalMinutes))
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
            Menu {
                ForEach(UserProfileStore.thinkingGoalOptions, id: \.self) { minutes in
                    Button(Self.goalLabel(minutes)) { profile.dailyThinkingGoalMinutes = minutes }
                }
            } label: {
                Text("Change")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.accentGreen)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    static func goalLabel(_ minutes: Int) -> String {
        minutes == 60 ? "1 hour" : "\(minutes) min"
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentGreenDim)
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.accentGreen)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text(value)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}

#Preview {
    NavigationStack {
        AccountView()
            .environmentObject(UsageStore())
            .environmentObject(ActivityStore())
            .environmentObject(FocusSessionStore())
            .environmentObject(XPStore())
            .environmentObject(JournalStore())
            .environmentObject(AssessmentStore())
            .environmentObject(UserProfileStore())
    }
}
