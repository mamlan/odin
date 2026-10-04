import Foundation

// How the same piece of state coming from two devices is reconciled. Pure value logic (no CloudKit),
// so it's easy to test and the rules live in one place.
//
// The guiding rule: a stale device must never be able to *lower* what someone has earned. Counters
// that only ever go up merge by taking the larger value; the current streak follows whichever side
// evaluated a more recent day; and an explicit reset wins through a generation number ("epoch")
// rather than by being a smaller number that the larger one would simply overwrite.
enum SyncMerge {
    // MARK: XP

    struct XP: Equatable {
        var totalXP: Int
        // XP spent (e.g. on streak freezes). Spendable balance is totalXP - spentXP, so both
        // numbers only ever grow and can each be merged with max().
        var spentXP: Int
    }

    static func xp(local: XP, remote: XP) -> XP {
        XP(totalXP: max(local.totalXP, remote.totalXP), spentXP: max(local.spentXP, remote.spentXP))
    }

    // MARK: Daily puzzle streak

    struct PuzzleProgress: Equatable {
        var streak: Int
        var longestStreak: Int
        var lastSolvedDay: String
    }

    static func puzzle(local: PuzzleProgress, remote: PuzzleProgress) -> PuzzleProgress {
        // "yyyy-MM-dd" strings compare chronologically; "" (never solved) sorts first.
        let streak: Int
        let day: String
        if local.lastSolvedDay == remote.lastSolvedDay {
            streak = max(local.streak, remote.streak)
            day = local.lastSolvedDay
        } else if local.lastSolvedDay > remote.lastSolvedDay {
            streak = local.streak
            day = local.lastSolvedDay
        } else {
            streak = remote.streak
            day = remote.lastSolvedDay
        }
        return PuzzleProgress(
            streak: streak,
            longestStreak: max(local.longestStreak, remote.longestStreak, streak),
            lastSolvedDay: day
        )
    }

    // MARK: Usage streak and totals

    struct UsageProgress: Equatable {
        // Bumped by "Reset progress". A higher epoch means a reset happened after the other side's
        // numbers were written, so that side's (larger) values must not resurrect.
        var epoch: Int
        var streak: Int
        var longestStreak: Int
        var totalLitersSaved: Double
        var streakFreezes: Int
        var lastEvaluatedDay: String
    }

    static func usage(local: UsageProgress, remote: UsageProgress) -> UsageProgress {
        if remote.epoch > local.epoch { return remote }
        if remote.epoch < local.epoch { return local }

        var merged = local
        merged.longestStreak = max(local.longestStreak, remote.longestStreak)
        merged.totalLitersSaved = max(local.totalLitersSaved, remote.totalLitersSaved)
        // Freezes are bought (+) and used (-), so neither max nor min is "right"; max errs toward
        // never taking away something the person paid XP for.
        merged.streakFreezes = max(local.streakFreezes, remote.streakFreezes)

        if local.lastEvaluatedDay == remote.lastEvaluatedDay {
            merged.streak = max(local.streak, remote.streak)
        } else if remote.lastEvaluatedDay > local.lastEvaluatedDay {
            merged.streak = remote.streak
            merged.lastEvaluatedDay = remote.lastEvaluatedDay
        }
        merged.longestStreak = max(merged.longestStreak, merged.streak)
        return merged
    }

    // MARK: User-edited settings

    /// Last-writer-wins for things people set by hand (limits, profile, schedule). Take the remote
    /// copy unless this device's own edit is *strictly* newer. Ties adopt the remote copy and send
    /// nothing back, which is what stops two devices from endlessly bouncing the same setting, and
    /// lets a freshly installed device (never edited anything) restore from iCloud.
    static func adoptsRemote(localEditedAt: Date, remoteEditedAt: Date) -> Bool {
        !(localEditedAt > remoteEditedAt)
    }

    /// The timestamp of "nobody has edited this yet".
    static let neverEdited = Date(timeIntervalSince1970: 0)

    // MARK: Lifetime counters

    /// Per-key maximum — lifetime counts only grow, so the larger of each is the more complete one.
    static func counts(local: [String: Int], remote: [String: Int]) -> [String: Int] {
        local.merging(remote) { max($0, $1) }
    }
}
