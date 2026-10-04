import SwiftUI

private func toggle<T: Hashable>(_ set: inout Set<T>, _ value: T) {
    if set.contains(value) { set.remove(value) } else { set.insert(value) }
}

// MARK: - 2. What would you like to improve?

struct OnboardingMotivationStep: View {
    @EnvironmentObject private var profile: UserProfileStore

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(title: "What would you like to improve?", subtitle: "Select all that apply.")
            VStack(spacing: 10) {
                ForEach(Motivation.allCases) { motivation in
                    let selected = profile.motivations.contains(motivation)
                    OnboardingOptionRow(title: motivation.rawValue, isSelected: selected) {
                        toggle(&profile.motivations, motivation)
                    } leading: {
                        OnboardingIconTile(systemName: motivation.iconName, isSelected: selected)
                    }
                }
            }
            .onboardingStretch()
        }
    }
}

// MARK: - 3. How do you usually use AI?

struct OnboardingUsageStep: View {
    @EnvironmentObject private var profile: UserProfileStore

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(title: "How do you usually use AI?", subtitle: "Select one or more.")
            VStack(spacing: 10) {
                ForEach(AIUsageStyle.allCases) { style in
                    let selected = profile.aiUsageStyles.contains(style)
                    OnboardingOptionRow(
                        title: style.rawValue,
                        subtitle: style.quote.map { "\u{201C}\($0)\u{201D}" },
                        isSelected: selected
                    ) {
                        select(style)
                    } leading: {
                        OnboardingIconTile(systemName: style.iconName, isSelected: selected)
                    }
                }
            }
            .onboardingStretch()
        }
    }

    // "A little of everything" already means "several of these", so it replaces specific picks
    // (and picking a specific one replaces it) rather than stacking on top.
    private func select(_ style: AIUsageStyle) {
        if style == .everything {
            profile.aiUsageStyles = profile.aiUsageStyles.contains(.everything) ? [] : [.everything]
        } else {
            profile.aiUsageStyles.remove(.everything)
            toggle(&profile.aiUsageStyles, style)
        }
    }
}

// MARK: - 6. Which AI apps do you use?

struct OnboardingAppsStep: View {
    @EnvironmentObject private var profile: UserProfileStore

    static let siteIds = ["chatgpt", "claude", "gemini", "perplexity", "copilot", "other"]

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(
                title: "Which AI apps do you use?",
                subtitle: "Select the apps you use. You can change this later in Settings."
            )
            VStack(spacing: 10) {
                ForEach(Self.siteIds, id: \.self) { siteId in
                    let selected = profile.selectedSiteIds.contains(siteId)
                    OnboardingOptionRow(title: AISiteCatalog.displayName(for: siteId), isSelected: selected) {
                        toggle(&profile.selectedSiteIds, siteId)
                    } leading: {
                        icon(for: siteId)
                    }
                }
            }
            .onboardingStretch()
        }
    }

    @ViewBuilder
    private func icon(for siteId: String) -> some View {
        if siteId == "other" {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(OnboardingStyle.hairline, lineWidth: 1)
                .frame(width: 34, height: 34)
                .overlay(Image(systemName: "plus").font(.system(size: 15, weight: .light)).foregroundStyle(AppTheme.textSecondary))
        } else {
            AppIconBadge(siteId: siteId, size: 34)
        }
    }
}

// MARK: - 7. When do you want to think independently?

enum FocusPreset: CaseIterable, Identifiable {
    case work, studying, morning, beforeBed, custom, later

    var id: Self { self }

    var title: String {
        switch self {
        case .work: return "During work"
        case .studying: return "During studying"
        case .morning: return "In the morning"
        case .beforeBed: return "Before bed"
        case .custom: return "Custom schedule"
        case .later: return "I\u{2019}ll decide later"
        }
    }

    var detail: String? {
        switch self {
        case .work: return "9 AM \u{2013} 5 PM, weekdays"
        case .studying: return "6 PM \u{2013} 10 PM"
        case .morning: return "6 AM \u{2013} 9 AM"
        case .beforeBed: return "9 PM \u{2013} 11:59 PM"
        case .custom, .later: return nil
        }
    }

    var iconName: String {
        switch self {
        case .work: return "briefcase"
        case .studying: return "graduationcap"
        case .morning: return "sunrise"
        case .beforeBed: return "moon"
        case .custom: return "calendar"
        case .later: return "clock"
        }
    }

    private static let everyDay: Set<Int> = [1, 2, 3, 4, 5, 6, 7]

    /// nil for "I'll decide later" — nothing is scheduled and Focus stays as it was.
    func schedule(customStart: Date, customEnd: Date, calendar: Calendar = .current) -> FocusSchedule? {
        switch self {
        case .work:
            return FocusSchedule(isEnabled: true, activeWeekdays: [2, 3, 4, 5, 6], startHour: 9, startMinute: 0, endHour: 17, endMinute: 0)
        case .studying:
            return FocusSchedule(isEnabled: true, activeWeekdays: Self.everyDay, startHour: 18, startMinute: 0, endHour: 22, endMinute: 0)
        case .morning:
            return FocusSchedule(isEnabled: true, activeWeekdays: Self.everyDay, startHour: 6, startMinute: 0, endHour: 9, endMinute: 0)
        case .beforeBed:
            return FocusSchedule(isEnabled: true, activeWeekdays: Self.everyDay, startHour: 21, startMinute: 0, endHour: 23, endMinute: 59)
        case .custom:
            let start = calendar.dateComponents([.hour, .minute], from: customStart)
            let end = calendar.dateComponents([.hour, .minute], from: customEnd)
            return FocusSchedule(
                isEnabled: true,
                activeWeekdays: Self.everyDay,
                startHour: start.hour ?? 9,
                startMinute: start.minute ?? 0,
                endHour: end.hour ?? 17,
                endMinute: end.minute ?? 0
            )
        case .later:
            return nil
        }
    }
}

struct OnboardingFocusStep: View {
    @Binding var preset: FocusPreset?
    @Binding var customStart: Date
    @Binding var customEnd: Date

    var customIsInvalid: Bool {
        preset == .custom && !(preset?.schedule(customStart: customStart, customEnd: customEnd)?.isValid ?? true)
    }

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(
                title: "When do you want to think independently?",
                subtitle: "Choose a time window, or set a custom one. You can fine-tune it later in Focus."
            )
            VStack(spacing: 10) {
                ForEach(FocusPreset.allCases) { option in
                    let selected = preset == option
                    OnboardingOptionRow(title: option.title, subtitle: option.detail, isSelected: selected) {
                        preset = selected ? nil : option
                    } leading: {
                        OnboardingIconTile(systemName: option.iconName, isSelected: selected)
                    }

                    if option == .custom && selected {
                        customPickers
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .animation(.easeInOut(duration: 0.2), value: preset)
            .onboardingStretch()
        }
    }

    private var customPickers: some View {
        VStack(spacing: 8) {
            HStack {
                Text("From")
                    .font(.system(size: 14))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                DatePicker("", selection: $customStart, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(AppTheme.accentGreen)
            }
            HStack {
                Text("To")
                    .font(.system(size: 14))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                DatePicker("", selection: $customEnd, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(AppTheme.accentGreen)
            }
            Text(customIsInvalid ? "End time needs to be after the start time." : "Applies every day. Pick specific days later in Focus.")
                .font(.system(size: 11))
                .foregroundStyle(customIsInvalid ? AppTheme.accentYellow : AppTheme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous)
                .stroke(OnboardingStyle.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous))
    }
}

// MARK: - 8. Let's start small

struct OnboardingGoalStep: View {
    @EnvironmentObject private var profile: UserProfileStore
    @Binding var goalChosen: Bool

    var body: some View {
        OnboardingScreen {
            OnboardingTitle(
                title: "Let\u{2019}s start small.",
                subtitle: "How much time would you like to spend thinking independently each day?"
            )
            VStack(spacing: 10) {
                ForEach(UserProfileStore.thinkingGoalOptions, id: \.self) { minutes in
                    let selected = goalChosen && profile.dailyThinkingGoalMinutes == minutes
                    Button {
                        profile.dailyThinkingGoalMinutes = minutes
                        goalChosen = true
                    } label: {
                        Text(AccountView.goalLabel(minutes))
                            .font(.system(size: 16, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? AppTheme.accentGreen : AppTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
                            .background(selected ? AppTheme.surfaceGreenTinted : AppTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous)
                                    .stroke(selected ? OnboardingStyle.selectedBorder : OnboardingStyle.hairline, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: OnboardingStyle.rowRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .animation(.easeOut(duration: 0.15), value: selected)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .onboardingStretch()
        }
    }
}
