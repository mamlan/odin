import Foundation
import CloudKit

// Local-first store, same shape as the Chrome extension's lib/storage.js (day-keyed usage,
// overrides, streak) — no backend yet, matching soccer-training-app's pre-backend AppDataStore
// pattern. Persists to UserDefaults; would move to an App Group container once AppBlockingService
// needs to share this state with a DeviceActivityMonitor extension process.
@MainActor
final class UsageStore: ObservableObject {
    struct Settings: Codable {
        var dailyMessageLimit: Int = 10
        var dailyOverrideLimit: Int = 2
        // An estimate, not a measurement — there's no way to observe a model's real water use from
        // a phone. ~5 mL per message sits between the ~0.3 mL providers report for on-site cooling
        // and the 10-50 mL researchers get when counting the water behind the electricity too. The
        // original 0.34 here was 1000x too high (it read like the 0.34 Wh energy figure as liters).
        var litersPerMessage: Double = Settings.estimatedLitersPerMessage
        nonisolated static let estimatedLitersPerMessage = 0.005
        nonisolated static let legacyLitersPerMessage = 0.34
        // Placeholder until onboarding establishes a real per-user baseline from the first
        // week of unrestricted usage (see product discussion). Water-saved math is meaningless
        // without this — it's the number everything else is measured against.
        var baselineDailyMessages: Int = 15
    }

    @Published private(set) var usage: DailyUsage
    @Published private(set) var streak: Int
    @Published private(set) var longestStreak: Int
    @Published private(set) var totalLitersSaved: Double
    // Completed days only (today's in-progress state lives in `usage`, not here) — read through
    // `status(forDay:)` if you need "today" folded in, e.g. for the contribution calendar.
    @Published private(set) var history: [String: DayRecord]
    @Published private(set) var hasCompletedOnboarding: Bool
    // Non-nil while the 7-day "measure my baseline" week is running (limits off, streak paused).
    @Published private(set) var measurementStartDay: String?
    @Published private(set) var measurementEndDay: String?
    // Set when a measurement week finishes so Home can show the result once; 0 = nothing to show.
    @Published private(set) var justMeasuredBaseline: Int
    // Bought with XP (see SettingsView) — auto-consumed by evaluateStreak to forgive exactly one
    // otherwise streak-breaking day. Capped so hoarding can't make the mechanic meaningless.
    @Published private(set) var streakFreezes: Int
    // True right after a freeze was spent to protect the streak, so Home can show it once.
    @Published private(set) var justUsedFreeze: Bool
    // didSet persists on every change — this was previously missing, so editing settings (e.g.
    // from the new Settings screen) silently didn't survive an app relaunch.
    @Published var settings: Settings {
        didSet {
            persistSettings()
            if !isApplyingRemoteChange {
                touchConfig()
                markUsageStateChanged()
            }
        }
    }

    // justMeasuredBaseline/justUsedFreeze stay local-only (one-time toast flags, same category as
    // XPStore.lastAward, per the approved plan). `history` syncs separately, per-day (see below).
    weak var cloudSync: CloudSyncService?
    // Guards against re-staging a change we just applied FROM CloudKit as if it were a new local
    // edit (settings' didSet can't otherwise tell the two apart).
    private var isApplyingRemoteChange = false

    private var lastEvaluatedDay: String
    // Bumped by "Reset progress" so a reset beats other devices' larger, older numbers when synced.
    private var progressEpoch: Int
    // When the user last changed limits/onboarding/measurement settings — drives last-writer-wins.
    private var configUpdatedAt: Date
    private let defaults: UserDefaults
    private let calendar: Calendar

    private static let usageKey = "rethink.usage"
    private static let streakKey = "rethink.streak"
    private static let longestStreakKey = "rethink.longestStreak"
    private static let totalLitersSavedKey = "rethink.totalLitersSaved"
    private static let historyKey = "rethink.history"
    private static let lastEvaluatedDayKey = "rethink.lastEvaluatedDay"
    private static let settingsKey = "rethink.settings"
    private static let onboardingKey = "rethink.onboardingComplete"
    private static let measurementStartKey = "rethink.measurementStartDay"
    private static let measurementEndKey = "rethink.measurementEndDay"
    private static let justMeasuredKey = "rethink.justMeasuredBaseline"
    private static let measurementDays = 7
    private static let streakFreezesKey = "rethink.streakFreezes"
    private static let justUsedFreezeKey = "rethink.justUsedFreeze"
    private static let waterEstimateMigrationKey = "rethink.migrations.waterEstimate.v1"
    private static let progressEpochKey = "rethink.progressEpoch"
    private static let configUpdatedAtKey = "rethink.configUpdatedAt"
    static let streakFreezeCost = 100
    static let maxStreakFreezes = 2

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar

        let today = Self.dayKey(for: Date(), calendar: calendar)

        if let data = defaults.data(forKey: Self.usageKey),
           let decoded = try? JSONDecoder().decode(DailyUsage.self, from: data) {
            usage = decoded
        } else {
            usage = .empty(day: today)
        }

        streak = defaults.integer(forKey: Self.streakKey)
        longestStreak = defaults.integer(forKey: Self.longestStreakKey)
        totalLitersSaved = defaults.double(forKey: Self.totalLitersSavedKey)
        lastEvaluatedDay = defaults.string(forKey: Self.lastEvaluatedDayKey) ?? ""
        progressEpoch = defaults.integer(forKey: Self.progressEpochKey)
        configUpdatedAt = defaults.object(forKey: Self.configUpdatedAtKey) as? Date ?? SyncMerge.neverEdited

        if let data = defaults.data(forKey: Self.historyKey),
           let decoded = try? JSONDecoder().decode([String: DayRecord].self, from: data) {
            history = decoded
        } else {
            history = [:]
        }

        if let data = defaults.data(forKey: Self.settingsKey),
           let decoded = try? JSONDecoder().decode(Settings.self, from: data) {
            settings = decoded
        } else {
            settings = Settings()
        }

        hasCompletedOnboarding = defaults.bool(forKey: Self.onboardingKey)
        measurementStartDay = defaults.string(forKey: Self.measurementStartKey)
        measurementEndDay = defaults.string(forKey: Self.measurementEndKey)
        justMeasuredBaseline = defaults.integer(forKey: Self.justMeasuredKey)
        streakFreezes = defaults.integer(forKey: Self.streakFreezesKey)
        justUsedFreeze = defaults.bool(forKey: Self.justUsedFreezeKey)

        migrateWaterEstimateIfNeeded()
        rolloverIfNeeded(today: today)
    }

    // One-time: devices that saved the old 0.34 L/message rate (and a running total built on it)
    // get both rescaled to the corrected estimate so "water saved" doesn't silently stay 68x too big.
    private func migrateWaterEstimateIfNeeded() {
        let key = Self.waterEstimateMigrationKey
        guard !defaults.bool(forKey: key) else { return }
        if settings.litersPerMessage == Settings.legacyLitersPerMessage {
            totalLitersSaved *= Settings.estimatedLitersPerMessage / Settings.legacyLitersPerMessage
            defaults.set(totalLitersSaved, forKey: Self.totalLitersSavedKey)
            settings.litersPerMessage = Settings.estimatedLitersPerMessage
        }
        defaults.set(true, forKey: key)
    }

    /// Adds a purchased freeze, capped at maxStreakFreezes. The caller (SettingsView) is
    /// responsible for actually spending the XP via XPStore.spend before calling this — UsageStore
    /// doesn't hold a reference to XPStore, same "stores composed at the view layer" pattern as
    /// ChallengeStore.checkForCompletions taking other stores as parameters.
    func addStreakFreeze() {
        guard streakFreezes < Self.maxStreakFreezes else { return }
        streakFreezes += 1
        defaults.set(streakFreezes, forKey: Self.streakFreezesKey)
        markUsageStateChanged()
    }

    func dismissFreezeUsedNotice() {
        justUsedFreeze = false
        defaults.set(false, forKey: Self.justUsedFreezeKey)
    }

    // MARK: Onboarding / baseline

    var isMeasuring: Bool {
        guard let end = measurementEndDay else { return false }
        return usage.day <= end
    }

    /// 1...7 while measuring, for "Day 3 of 7" copy.
    var measurementDayNumber: Int {
        guard let start = measurementStartDay,
              let startDate = Self.date(from: start, calendar: calendar),
              let todayDate = Self.date(from: usage.day, calendar: calendar) else { return 1 }
        let days = calendar.dateComponents([.day], from: startDate, to: todayDate).day ?? 0
        return min(Self.measurementDays, max(1, days + 1))
    }

    /// "I know roughly what I use" path — baseline and limit are set immediately.
    func completeOnboarding(baseline: Int, dailyLimit: Int) {
        settings.baselineDailyMessages = max(1, baseline)
        settings.dailyMessageLimit = max(1, dailyLimit)
        finishOnboarding()
    }

    /// "Measure first" path — limits are off for a week, then baseline and limit are derived
    /// from what was actually used (see finishMeasurementIfNeeded).
    func startMeasurementWeek() {
        let start = Self.dayKey(for: Date(), calendar: calendar)
        let endDate = calendar.date(byAdding: .day, value: Self.measurementDays - 1, to: Date()) ?? Date()
        measurementStartDay = start
        measurementEndDay = Self.dayKey(for: endDate, calendar: calendar)
        defaults.set(measurementStartDay, forKey: Self.measurementStartKey)
        defaults.set(measurementEndDay, forKey: Self.measurementEndKey)
        finishOnboarding()
    }

    func dismissMeasurementResult() {
        justMeasuredBaseline = 0
        defaults.set(0, forKey: Self.justMeasuredKey)
    }

    private func finishOnboarding() {
        hasCompletedOnboarding = true
        defaults.set(true, forKey: Self.onboardingKey)
        touchConfig()
        markUsageStateChanged()
    }

    // Runs on the first rollover after the measurement window closes. Limit defaults to 60% of
    // the measured baseline — a meaningful cut without being punishing; editable in Settings.
    private func finishMeasurementIfNeeded(today: String) {
        guard let end = measurementEndDay, today > end else { return }
        let measured = history.values.filter { $0.measuring }
        if !measured.isEmpty {
            let average = Double(measured.reduce(0) { $0 + $1.count }) / Double(measured.count)
            let baseline = max(1, Int(average.rounded()))
            settings.baselineDailyMessages = baseline
            settings.dailyMessageLimit = max(1, Int((Double(baseline) * 0.6).rounded()))
            justMeasuredBaseline = baseline
            defaults.set(baseline, forKey: Self.justMeasuredKey)
        }
        measurementStartDay = nil
        measurementEndDay = nil
        defaults.removeObject(forKey: Self.measurementStartKey)
        defaults.removeObject(forKey: Self.measurementEndKey)
        touchConfig()
        markUsageStateChanged()
    }

    var effectiveLimit: Int {
        // Limits are off during the baseline-measurement week.
        isMeasuring ? 999 : settings.dailyMessageLimit + usage.overrides
    }

    var remaining: Int {
        max(0, effectiveLimit - usage.count)
    }

    var overridesRemaining: Int {
        max(0, settings.dailyOverrideLimit - usage.overrides)
    }

    // Water saved by sending FEWER messages than your baseline, not water spent on the ones you
    // did send — usage.count going up should shrink this, not grow it.
    var litersSavedToday: Double {
        let messagesAvoided = max(0, settings.baselineDailyMessages - usage.count)
        return (Double(messagesAvoided) * settings.litersPerMessage * 100).rounded() / 100
    }

    // Same "messages avoided vs. baseline" idea as litersSavedToday, converted to minutes using
    // a rough average-time-per-AI-message constant — as much a guess as litersPerMessage is.
    private static let minutesSavedPerMessage: Double = 2

    var timeSavedTodayMinutes: Int {
        let messagesAvoided = max(0, settings.baselineDailyMessages - usage.count)
        return Int(Double(messagesAvoided) * Self.minutesSavedPerMessage)
    }

    // Same message-to-minutes estimate, applied the other direction — not "avoided," but actual
    // time spent. Powers Home's Thinking Score hero ("AI usage" side of the ratio). Same honesty
    // caveat as litersPerMessage/timeSavedTodayMinutes: a real number derived from a rough
    // constant, not a measured one.
    func aiMinutes(forDay dayKey: String) -> Int {
        Int(Double(messageCount(forDay: dayKey)) * Self.minutesSavedPerMessage)
    }

    var aiMinutesToday: Int { aiMinutes(forDay: usage.day) }

    /// Consecutive hours with zero AI messages, counting backward from right now — full days
    /// come from `history`, today's partial contribution comes from elapsed time since midnight
    /// (only if today is clean so far). Distinct from `streak`, which allows staying at/under the
    /// limit, not just zero.
    var hoursWithoutAI: Int {
        var hours = 0
        if usage.count == 0 {
            hours += Int(Date().timeIntervalSince(calendar.startOfDay(for: Date())) / 3600)
        } else {
            return 0
        }

        var cursor = calendar.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        while true {
            let key = Self.dayKey(for: cursor, calendar: calendar)
            guard let record = history[key], record.count == 0 else { break }
            hours += 24
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return hours
    }

    func recordMessage(siteId: String) {
        rolloverIfNeeded(today: Self.dayKey(for: Date(), calendar: calendar))
        usage.count += 1
        usage.bySite[siteId, default: 0] += 1
        persistUsage()
    }

    func requestOverride() {
        rolloverIfNeeded(today: Self.dayKey(for: Date(), calendar: calendar))
        guard usage.overrides < settings.dailyOverrideLimit else { return }
        usage.overrides += 1
        persistUsage()
    }

    /// Call this whenever the app becomes active — it's the only hook a local-only store has for
    /// noticing a day boundary passed while the app wasn't running. A background evaluation (via
    /// AppBlockingService's DeviceActivityMonitor extension, once that's wired up) would let the
    /// streak survive days the user never opens Rethink itself, matching the "passive streak,
    /// not a check-in ritual" intent from the product discussion — not implemented yet.
    func refreshForNewDayIfNeeded() {
        rolloverIfNeeded(today: Self.dayKey(for: Date(), calendar: calendar))
    }

    private func rolloverIfNeeded(today: String) {
        guard usage.day != today else { return }
        evaluateStreak(completedDay: usage, today: today)
        usage = .empty(day: today)
        persistUsage()
        finishMeasurementIfNeeded(today: today)
    }

    // A day only counts toward the streak if raw usage stayed within the *base* daily limit —
    // deliberately not effectiveLimit. Using an override to survive a heavy day still breaks the
    // streak; that's what gives the separate "no overrides this week" badge real teeth instead of
    // being redundant with this one.
    private func evaluateStreak(completedDay: DailyUsage, today: String) {
        guard !completedDay.day.isEmpty else { return }

        if let end = measurementEndDay, completedDay.day <= end {
            // Measurement-week day: record it for the baseline average, but it doesn't count
            // toward streaks or water saved (there was no limit or baseline to measure against).
            history[completedDay.day] = DayRecord(
                count: completedDay.count,
                overridesUsed: 0,
                baseLimit: 0,
                bySite: completedDay.bySite,
                measuring: true
            )
            persistHistory()
            cloudSync?.markChanged(recordID: DayRecord.cloudRecordID(day: completedDay.day), recordType: DayRecord.cloudRecordType)
            lastEvaluatedDay = completedDay.day
            defaults.set(lastEvaluatedDay, forKey: Self.lastEvaluatedDayKey)
            markUsageStateChanged()
            return
        }

        let messagesAvoided = max(0, settings.baselineDailyMessages - completedDay.count)
        totalLitersSaved += Double(messagesAvoided) * settings.litersPerMessage
        defaults.set(totalLitersSaved, forKey: Self.totalLitersSavedKey)

        history[completedDay.day] = DayRecord(
            count: completedDay.count,
            overridesUsed: completedDay.overrides,
            baseLimit: settings.dailyMessageLimit,
            bySite: completedDay.bySite
        )
        persistHistory()
        cloudSync?.markChanged(recordID: DayRecord.cloudRecordID(day: completedDay.day), recordType: DayRecord.cloudRecordType)

        let wasClean = completedDay.count <= settings.dailyMessageLimit
        let isConsecutive = lastEvaluatedDay.isEmpty
            ? false
            : Self.isNextDay(after: lastEvaluatedDay, equals: completedDay.day, calendar: calendar)
        // Exactly one calendar day skipped (app wasn't opened that day) — the one shape of gap a
        // single streak freeze can cover. A gap of 2+ days is too much for one freeze to forgive.
        let isOneDayGap = !lastEvaluatedDay.isEmpty
            && Self.isDayAfterNext(after: lastEvaluatedDay, equals: completedDay.day, calendar: calendar)
        let gapSinceLastEvaluation = !lastEvaluatedDay.isEmpty && !isConsecutive && !isOneDayGap
            && lastEvaluatedDay != completedDay.day

        if wasClean && (isConsecutive || lastEvaluatedDay.isEmpty) {
            streak += 1
        } else if wasClean && isOneDayGap && streak > 0 && useStreakFreezeIfAvailable() {
            // One day was missed, but today is clean and a freeze covers the gap — continues as
            // if there'd been no gap at all.
            streak += 1
        } else if !wasClean && isConsecutive && streak > 0 && useStreakFreezeIfAvailable() {
            // Went over the limit today, but a freeze protects the streak — preserved, not
            // extended, since today itself wasn't clean.
        } else if gapSinceLastEvaluation || isOneDayGap {
            // One or more days passed without the app evaluating them (not opened), or a one-day
            // gap with no freeze available — can't verify those days were clean, so the streak
            // can't safely carry over.
            streak = wasClean ? 1 : 0
        } else if !wasClean {
            streak = 0
        }

        longestStreak = max(longestStreak, streak)
        lastEvaluatedDay = completedDay.day
        defaults.set(streak, forKey: Self.streakKey)
        defaults.set(longestStreak, forKey: Self.longestStreakKey)
        defaults.set(lastEvaluatedDay, forKey: Self.lastEvaluatedDayKey)
        markUsageStateChanged()
    }

    private func useStreakFreezeIfAvailable() -> Bool {
        guard streakFreezes > 0 else { return false }
        streakFreezes -= 1
        justUsedFreeze = true
        defaults.set(streakFreezes, forKey: Self.streakFreezesKey)
        defaults.set(true, forKey: Self.justUsedFreezeKey)
        return true
    }

    /// Raw message count for a single day (today included, live from `usage`), used by the
    /// weekly report card and the Stats line graph rather than the points-based scoring above.
    func messageCount(forDay dayKey: String) -> Int {
        dayKey == usage.day ? usage.count : (history[dayKey]?.count ?? 0)
    }

    func totalMessages(forLastDays days: Int, offsetDays: Int = 0) -> Int {
        (offsetDays..<(offsetDays + days)).reduce(into: 0) { total, offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return }
            total += messageCount(forDay: Self.dayKey(for: date, calendar: calendar))
        }
    }

    /// Oldest-to-newest daily counts, for charting — `forLastDays: 14` returns 14 points ending
    /// today.
    func dailyMessageCounts(forLastDays days: Int) -> [(date: Date, count: Int)] {
        let points: [(date: Date, count: Int)] = (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (date: date, count: messageCount(forDay: Self.dayKey(for: date, calendar: calendar)))
        }
        return Array(points.reversed())
    }

    // Sums bySite across the trailing window, today included (from `usage`, since it isn't in
    // `history` yet). Powers both HomeView's "today" card (forLastDays: 1) and ProfileView's
    // longer-range breakdown.
    func bySiteTotals(forLastDays days: Int) -> [String: Int] {
        var totals = days >= 1 ? usage.bySite : [:]

        for offset in 1..<max(days, 1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let record = history[Self.dayKey(for: date, calendar: calendar)]
            guard let record else { continue }
            for (site, count) in record.bySite {
                totals[site, default: 0] += count
            }
        }

        return totals
    }

    /// Overwrites local state with a plausible 30-day history so the app looks lived-in —
    /// Account's "Load demo data" action and onboarding's "Try with demo data" skip. Bypasses the
    /// day-rollover machinery entirely (it only knows how to evaluate a yesterday→today
    /// transition) and writes `history`/`usage`/streak fields directly instead. Dev/demo
    /// convenience data only — intentionally not staged to CloudKit (see `evaluateStreak`).
    func seedDemoData(siteIds: [String]) {
        var rng = SeededGenerator(seed: 20260928)
        let today = Self.dayKey(for: Date(), calendar: calendar)

        var newHistory: [String: DayRecord] = [:]
        for offset in 1...30 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let key = Self.dayKey(for: date, calendar: calendar)
            // A light miss every ~9 days keeps the streak/calendar honest rather than a suspicious
            // unbroken line.
            let isOverLimit = offset % 9 == 0
            let count = isOverLimit
                ? Int.random(in: settings.dailyMessageLimit + 1...settings.dailyMessageLimit + 5, using: &rng)
                : Int.random(in: 0...settings.dailyMessageLimit, using: &rng)
            var bySite: [String: Int] = [:]
            var remaining = count
            for site in siteIds.shuffled(using: &rng) where remaining > 0 {
                let take = Int.random(in: 0...remaining, using: &rng)
                guard take > 0 else { continue }
                bySite[site, default: 0] += take
                remaining -= take
            }
            if remaining > 0, let first = siteIds.first { bySite[first, default: 0] += remaining }
            newHistory[key] = DayRecord(count: count, overridesUsed: isOverLimit ? 1 : 0, baseLimit: settings.dailyMessageLimit, bySite: bySite)
        }
        history = newHistory

        let todayCount = min(settings.dailyMessageLimit, Int.random(in: 1...max(1, settings.dailyMessageLimit - 2), using: &rng))
        var todayBySite: [String: Int] = [:]
        var remainingToday = todayCount
        for site in siteIds.shuffled(using: &rng) where remainingToday > 0 {
            let take = Int.random(in: 0...remainingToday, using: &rng)
            guard take > 0 else { continue }
            todayBySite[site, default: 0] += take
            remainingToday -= take
        }
        usage = DailyUsage(day: today, count: todayCount, bySite: todayBySite, overrides: 0)

        streak = 6
        longestStreak = 14
        totalLitersSaved = 0.45
        lastEvaluatedDay = Self.dayKey(for: calendar.date(byAdding: .day, value: -1, to: Date()) ?? Date(), calendar: calendar)
        streakFreezes = 1
        justUsedFreeze = false
        hasCompletedOnboarding = true

        persistUsage()
        persistHistory()
        defaults.set(streak, forKey: Self.streakKey)
        defaults.set(longestStreak, forKey: Self.longestStreakKey)
        defaults.set(totalLitersSaved, forKey: Self.totalLitersSavedKey)
        defaults.set(lastEvaluatedDay, forKey: Self.lastEvaluatedDayKey)
        defaults.set(streakFreezes, forKey: Self.streakFreezesKey)
        defaults.set(justUsedFreeze, forKey: Self.justUsedFreezeKey)
        defaults.set(true, forKey: Self.onboardingKey)
    }

    /// Wipes all local progress — settings are left untouched. Intended for the Settings
    /// screen's "reset progress" action and for development use.
    func resetAllProgress() {
        let clearedDays = Array(history.keys)
        progressEpoch += 1
        defaults.set(progressEpoch, forKey: Self.progressEpochKey)
        usage = .empty(day: Self.dayKey(for: Date(), calendar: calendar))
        streak = 0
        longestStreak = 0
        totalLitersSaved = 0
        history = [:]
        lastEvaluatedDay = ""
        streakFreezes = 0
        justUsedFreeze = false

        persistUsage()
        persistHistory()
        defaults.set(streak, forKey: Self.streakKey)
        defaults.set(longestStreak, forKey: Self.longestStreakKey)
        defaults.set(totalLitersSaved, forKey: Self.totalLitersSavedKey)
        defaults.set(lastEvaluatedDay, forKey: Self.lastEvaluatedDayKey)
        defaults.set(streakFreezes, forKey: Self.streakFreezesKey)
        defaults.set(justUsedFreeze, forKey: Self.justUsedFreezeKey)
        for day in clearedDays {
            cloudSync?.markDeleted(recordID: DayRecord.cloudRecordID(day: day), recordType: DayRecord.cloudRecordType)
        }
        markUsageStateChanged()
    }

    private func persistUsage() {
        guard let data = try? JSONEncoder().encode(usage) else { return }
        defaults.set(data, forKey: Self.usageKey)
    }

    private func persistHistory() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: Self.historyKey)
    }

    private func persistSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.settingsKey)
    }

    /// Status for any day, including today (folded in live from `usage` rather than `history`,
    /// since today isn't recorded there until the next rollover).
    func status(forDay dayKey: String) -> DayStatus {
        if dayKey == usage.day {
            let record = DayRecord(count: usage.count, overridesUsed: usage.overrides, baseLimit: settings.dailyMessageLimit, measuring: isMeasuring)
            return DayStatus(record: record)
        }
        return DayStatus(record: history[dayKey])
    }

    nonisolated static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func date(from dayKey: String, calendar: Calendar) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: dayKey)
    }

    private static func isNextDay(after dayKey: String, equals candidateKey: String, calendar: Calendar) -> Bool {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        guard let day = formatter.date(from: dayKey),
              let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return false }
        return Self.dayKey(for: nextDay, calendar: calendar) == candidateKey
    }

    private static func isDayAfterNext(after dayKey: String, equals candidateKey: String, calendar: Calendar) -> Bool {
        guard let day = date(from: dayKey, calendar: calendar),
              let twoDaysLater = calendar.date(byAdding: .day, value: 2, to: day) else { return false }
        return Self.dayKey(for: twoDaysLater, calendar: calendar) == candidateKey
    }

    private func touchConfig() {
        configUpdatedAt = Date()
        defaults.set(configUpdatedAt, forKey: Self.configUpdatedAtKey)
    }

    private func markUsageStateChanged() {
        cloudSync?.markChanged(recordID: Self.usageStateRecordID, recordType: Self.usageStateRecordType)
    }
}

// MARK: - CloudKit sync (see Sources/Services/CloudSync/) — two record shapes in one store:
// DayRecord per completed day (list, recordName = the day string itself for idempotent
// upsert-by-day), plus one fixed-ID UsageState record for settings/streak. justMeasuredBaseline/
// justUsedFreeze stay local-only (one-time toast flags, per the approved plan).

extension DayRecord {
    static let cloudRecordType: CKRecord.RecordType = "DayRecord"

    static func cloudRecordID(day: String) -> CKRecord.ID {
        CKRecord.ID(recordName: day, zoneID: CloudSyncService.zoneID)
    }

    func makeCloudRecord(day: String) -> CKRecord {
        let record = CKRecord(recordType: Self.cloudRecordType, recordID: Self.cloudRecordID(day: day))
        record["count"] = count
        record["overridesUsed"] = overridesUsed
        record["baseLimit"] = baseLimit
        if let bySiteData = try? JSONEncoder().encode(bySite) { record["bySite"] = bySiteData }
        record["measuring"] = measuring
        return record
    }

    // Returns the day string alongside the decoded record since DayRecord itself carries no
    // identity — the day is its key in UsageStore.history, not a stored field.
    static func fromCloudRecord(_ record: CKRecord) -> (day: String, dayRecord: DayRecord)? {
        let count: Int? = record["count"]
        let overridesUsed: Int? = record["overridesUsed"]
        let baseLimit: Int? = record["baseLimit"]
        let bySiteData: Data? = record["bySite"]
        let measuring: Bool? = record["measuring"]
        guard let count, let overridesUsed, let baseLimit, let measuring else { return nil }
        let bySite = bySiteData.flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        return (record.recordID.recordName, DayRecord(count: count, overridesUsed: overridesUsed, baseLimit: baseLimit, bySite: bySite, measuring: measuring))
    }
}

extension UsageStore: CloudSyncable {
    static let usageStateRecordType: CKRecord.RecordType = "UsageState"
    private static var usageStateRecordID: CKRecord.ID {
        CKRecord.ID(recordName: "UsageState", zoneID: CloudSyncService.zoneID)
    }

    func cloudRecord(for recordID: CKRecord.ID) -> CKRecord? {
        if recordID == Self.usageStateRecordID {
            return makeStateCloudRecord()
        }
        return history[recordID.recordName]?.makeCloudRecord(day: recordID.recordName)
    }

    func applyCloudRecord(_ record: CKRecord) {
        if record.recordID == Self.usageStateRecordID {
            applyStateCloudRecord(record)
            return
        }
        guard record.recordType == DayRecord.cloudRecordType,
              let (day, dayRecord) = DayRecord.fromCloudRecord(record) else { return }
        history[day] = dayRecord
        persistHistory()
    }

    func allCloudRecordIdentifiers() -> [(id: CKRecord.ID, type: CKRecord.RecordType)] {
        history.keys.map { (DayRecord.cloudRecordID(day: $0), DayRecord.cloudRecordType) }
            + [(Self.usageStateRecordID, Self.usageStateRecordType)]
    }

    func applyCloudDeletion(_ recordID: CKRecord.ID) {
        guard recordID != Self.usageStateRecordID else { return }
        history.removeValue(forKey: recordID.recordName)
        persistHistory()
    }

    private func makeStateCloudRecord() -> CKRecord {
        let record = CKRecord(recordType: Self.usageStateRecordType, recordID: Self.usageStateRecordID)
        record["dailyMessageLimit"] = settings.dailyMessageLimit
        record["dailyOverrideLimit"] = settings.dailyOverrideLimit
        record["litersPerMessage"] = settings.litersPerMessage
        record["baselineDailyMessages"] = settings.baselineDailyMessages
        record["streak"] = streak
        record["longestStreak"] = longestStreak
        record["totalLitersSaved"] = totalLitersSaved
        record["streakFreezes"] = streakFreezes
        record["hasCompletedOnboarding"] = hasCompletedOnboarding
        if let measurementStartDay { record["measurementStartDay"] = measurementStartDay }
        if let measurementEndDay { record["measurementEndDay"] = measurementEndDay }
        record["lastEvaluatedDay"] = lastEvaluatedDay
        record["progressEpoch"] = progressEpoch
        record["configUpdatedAt"] = configUpdatedAt
        return record
    }

    // Two kinds of state, merged differently (see SyncMerge): progress (streak, totals, freezes) merges
    // so a stale device can't lower it and a reset can't be undone; settings (limits, onboarding,
    // measurement window) are last-writer-wins by the time they were edited.
    private func applyStateCloudRecord(_ record: CKRecord) {
        let dailyMessageLimit: Int? = record["dailyMessageLimit"]
        let dailyOverrideLimit: Int? = record["dailyOverrideLimit"]
        let baselineDailyMessages: Int? = record["baselineDailyMessages"]
        let streak: Int? = record["streak"]
        let longestStreak: Int? = record["longestStreak"]
        let totalLitersSaved: Double? = record["totalLitersSaved"]
        let streakFreezes: Int? = record["streakFreezes"]
        let hasCompletedOnboarding: Bool? = record["hasCompletedOnboarding"]
        let measurementStartDay: String? = record["measurementStartDay"]
        let measurementEndDay: String? = record["measurementEndDay"]
        let lastEvaluatedDay: String? = record["lastEvaluatedDay"]
        let remoteEpoch: Int? = record["progressEpoch"]
        let remoteConfigAt: Date? = record["configUpdatedAt"]
        guard
            let dailyMessageLimit, let dailyOverrideLimit, let baselineDailyMessages,
            let streak, let longestStreak, let totalLitersSaved, let streakFreezes, let hasCompletedOnboarding
        else { return }

        // Progress
        let remoteProgress = SyncMerge.UsageProgress(
            epoch: remoteEpoch ?? 0,
            streak: streak,
            longestStreak: longestStreak,
            totalLitersSaved: totalLitersSaved,
            streakFreezes: streakFreezes,
            lastEvaluatedDay: lastEvaluatedDay ?? ""
        )
        let localProgress = SyncMerge.UsageProgress(
            epoch: progressEpoch,
            streak: self.streak,
            longestStreak: self.longestStreak,
            totalLitersSaved: self.totalLitersSaved,
            streakFreezes: self.streakFreezes,
            lastEvaluatedDay: self.lastEvaluatedDay
        )
        let merged = SyncMerge.usage(local: localProgress, remote: remoteProgress)
        self.streak = merged.streak
        self.longestStreak = merged.longestStreak
        self.totalLitersSaved = merged.totalLitersSaved
        self.streakFreezes = merged.streakFreezes
        self.lastEvaluatedDay = merged.lastEvaluatedDay
        progressEpoch = merged.epoch
        defaults.set(merged.streak, forKey: Self.streakKey)
        defaults.set(merged.longestStreak, forKey: Self.longestStreakKey)
        defaults.set(merged.totalLitersSaved, forKey: Self.totalLitersSavedKey)
        defaults.set(merged.streakFreezes, forKey: Self.streakFreezesKey)
        defaults.set(merged.lastEvaluatedDay, forKey: Self.lastEvaluatedDayKey)
        defaults.set(merged.epoch, forKey: Self.progressEpochKey)

        // Settings
        let adoptRemoteConfig = SyncMerge.adoptsRemote(localEditedAt: configUpdatedAt, remoteEditedAt: remoteConfigAt ?? SyncMerge.neverEdited)
        if adoptRemoteConfig {
            isApplyingRemoteChange = true
            settings = Settings(
                dailyMessageLimit: dailyMessageLimit,
                dailyOverrideLimit: dailyOverrideLimit,
                // Local constant, never taken from a remote record (older builds synced the old rate).
                litersPerMessage: settings.litersPerMessage,
                baselineDailyMessages: baselineDailyMessages
            )
            isApplyingRemoteChange = false

            self.hasCompletedOnboarding = hasCompletedOnboarding
            self.measurementStartDay = measurementStartDay
            self.measurementEndDay = measurementEndDay
            configUpdatedAt = remoteConfigAt ?? SyncMerge.neverEdited
            defaults.set(hasCompletedOnboarding, forKey: Self.onboardingKey)
            if let measurementStartDay {
                defaults.set(measurementStartDay, forKey: Self.measurementStartKey)
            } else {
                defaults.removeObject(forKey: Self.measurementStartKey)
            }
            if let measurementEndDay {
                defaults.set(measurementEndDay, forKey: Self.measurementEndKey)
            } else {
                defaults.removeObject(forKey: Self.measurementEndKey)
            }
            defaults.set(configUpdatedAt, forKey: Self.configUpdatedAtKey)
        }

        // If this device holds something the server didn't (merged progress, or a newer settings
        // edit), send it back so every device converges.
        if merged != remoteProgress || !adoptRemoteConfig { markUsageStateChanged() }
    }
}
