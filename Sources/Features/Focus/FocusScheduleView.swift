import SwiftUI

// Reached from the Focus tab's toolbar icon (moved here from Profile). Two independent things
// live here: a recurring per-weekday time window during which selected AI apps stay shielded
// (AppBlockingService.applyFocusSchedule, enforced via a DeviceActivitySchedule per active
// weekday — see AppBlockingConstants.scheduleActivityName), and the pre-existing daily-message-
// budget controls that trigger their own, independent shield. Either one alone is enough to keep
// the shield up; see BlockingState.shouldShieldBeActive.
struct FocusScheduleView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var scheduleStore: FocusScheduleStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                scheduleCard

                Text("Daily budget")
                    .font(.statLabel)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)

                stepperRow(
                    title: "Daily message limit",
                    subtitle: "Messages allowed per day before blocking",
                    value: Binding(
                        get: { usageStore.settings.dailyMessageLimit },
                        set: { usageStore.settings.dailyMessageLimit = $0 }
                    ),
                    range: 1...100
                )

                stepperRow(
                    title: "Daily override limit",
                    subtitle: "Extra one-off messages allowed after hitting the limit",
                    value: Binding(
                        get: { usageStore.settings.dailyOverrideLimit },
                        set: { usageStore.settings.dailyOverrideLimit = $0 }
                    ),
                    range: 0...10
                )

                stepperRow(
                    title: "Baseline messages per day",
                    subtitle: "Water and time saved are measured against this",
                    value: Binding(
                        get: { usageStore.settings.baselineDailyMessages },
                        set: { usageStore.settings.baselineDailyMessages = $0 }
                    ),
                    range: 1...200
                )

                streakFreezeRow
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Focus Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
        .onChange(of: usageStore.settings.dailyMessageLimit) { _, newLimit in
            guard appBlockingService.isAuthorized, appBlockingService.hasSelection else { return }
            appBlockingService.startMonitoring(dailyLimitMinutes: newLimit * AppBlockingService.minutesPerMessage)
        }
        .onChange(of: scheduleStore.schedule) { _, newSchedule in
            appBlockingService.applyFocusSchedule(newSchedule)
        }
    }

    // MARK: Schedule

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(
                get: { scheduleStore.schedule.isEnabled },
                set: { scheduleStore.schedule.isEnabled = $0 }
            )) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Protection schedule")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Shield selected AI apps automatically during this window")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accentGreen)

            if scheduleStore.schedule.isEnabled {
                weekdayPicker

                HStack(spacing: 12) {
                    timePicker(title: "Starts", hour: Binding(
                        get: { scheduleStore.schedule.startHour },
                        set: { scheduleStore.schedule.startHour = $0 }
                    ), minute: Binding(
                        get: { scheduleStore.schedule.startMinute },
                        set: { scheduleStore.schedule.startMinute = $0 }
                    ))
                    timePicker(title: "Ends", hour: Binding(
                        get: { scheduleStore.schedule.endHour },
                        set: { scheduleStore.schedule.endHour = $0 }
                    ), minute: Binding(
                        get: { scheduleStore.schedule.endMinute },
                        set: { scheduleStore.schedule.endMinute = $0 }
                    ))
                }

                if !scheduleStore.schedule.isValid {
                    hint(icon: "exclamationmark.triangle.fill", text: "End time must be after the start time.", color: AppTheme.accentRed)
                } else if scheduleStore.schedule.activeWeekdays.isEmpty {
                    hint(icon: "exclamationmark.triangle.fill", text: "Pick at least one day.", color: AppTheme.accentRed)
                } else if !appBlockingService.hasSelection {
                    hint(icon: "info.circle.fill", text: "Select AI apps under AI Apps to enforce this.", color: AppTheme.textTertiary)
                } else {
                    hint(icon: "checkmark.circle.fill", text: scheduleSummary, color: AppTheme.accentGreen)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var weekdayPicker: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { weekday in
                let isOn = scheduleStore.schedule.activeWeekdays.contains(weekday)
                Button {
                    if isOn {
                        scheduleStore.schedule.activeWeekdays.remove(weekday)
                    } else {
                        scheduleStore.schedule.activeWeekdays.insert(weekday)
                    }
                } label: {
                    Text(FocusSchedule.weekdayLabel(weekday))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isOn ? AppTheme.onAccentGreen : AppTheme.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(isOn ? AppTheme.accentGreen : AppTheme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(FocusSchedule.weekdayFullName(weekday))
            }
        }
    }

    private func timePicker(title: String, hour: Binding<Int>, minute: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
            DatePicker(
                "",
                selection: Binding(
                    get: { dateFrom(hour: hour.wrappedValue, minute: minute.wrappedValue) },
                    set: { date in
                        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                        hour.wrappedValue = components.hour ?? 0
                        minute.wrappedValue = components.minute ?? 0
                    }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .tint(AppTheme.accentGreen)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dateFrom(hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components) ?? Date()
    }

    private var scheduleSummary: String {
        let schedule = scheduleStore.schedule
        let days = (1...7).filter { schedule.activeWeekdays.contains($0) }.map { FocusSchedule.weekdayLabel($0) }.joined(separator: " ")
        return "Active \(days), \(schedule.startTimeLabel)–\(schedule.endTimeLabel)"
    }

    private func hint(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(color)
            Text(text)
                .font(.appCaption)
                .foregroundStyle(color)
        }
    }

    // MARK: Daily budget

    private func stepperRow(title: String, subtitle: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(subtitle)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)

            Stepper(value: value, in: range) {
                Text("\(value.wrappedValue)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .tint(AppTheme.accentGreen)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var streakFreezeRow: some View {
        let atCap = usageStore.streakFreezes >= UsageStore.maxStreakFreezes
        let canAfford = xpStore.spendableXP >= UsageStore.streakFreezeCost

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Streak freeze")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Forgives one missed or over-limit day. You have \(usageStore.streakFreezes) of \(UsageStore.maxStreakFreezes).")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "snowflake")
                    .font(.system(size: 18))
                    .foregroundStyle(AppTheme.accentGreen)
            }

            PrimaryButton(title: atCap ? "At limit" : "Buy for \(UsageStore.streakFreezeCost) XP", isEnabled: !atCap && canAfford) {
                guard xpStore.spend(UsageStore.streakFreezeCost, reason: "Streak freeze") else { return }
                usageStore.addStreakFreeze()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}

#Preview {
    NavigationStack {
        FocusScheduleView()
            .environmentObject(UsageStore())
            .environmentObject(XPStore())
            .environmentObject(AppBlockingService())
            .environmentObject(FocusScheduleStore())
    }
}
