import XCTest
@testable import OdinApp

// The rules that decide whether syncing can lose someone's progress. The recurring theme: a stale
// device must never be able to lower what a person has earned.
final class SyncMergeTests: XCTestCase {
    // MARK: XP

    func testStaleDeviceCannotLowerXP() {
        let current = SyncMerge.XP(totalXP: 500, spentXP: 100)
        let stale = SyncMerge.XP(totalXP: 120, spentXP: 0)
        XCTAssertEqual(SyncMerge.xp(local: stale, remote: current), current)
        XCTAssertEqual(SyncMerge.xp(local: current, remote: stale), current)
    }

    func testXPFieldsMergeIndependently() {
        let merged = SyncMerge.xp(local: .init(totalXP: 500, spentXP: 0), remote: .init(totalXP: 300, spentXP: 200))
        XCTAssertEqual(merged, .init(totalXP: 500, spentXP: 200))
    }

    // MARK: Puzzle streak

    func testNewerPuzzleDayWinsInEitherDirection() {
        let recent = SyncMerge.PuzzleProgress(streak: 5, longestStreak: 9, lastSolvedDay: "2026-10-03")
        let old = SyncMerge.PuzzleProgress(streak: 1, longestStreak: 2, lastSolvedDay: "2026-09-20")
        XCTAssertEqual(SyncMerge.puzzle(local: old, remote: recent), recent)
        XCTAssertEqual(SyncMerge.puzzle(local: recent, remote: old), recent)
    }

    func testSameDayTakesLargerStreak() {
        let a = SyncMerge.PuzzleProgress(streak: 5, longestStreak: 9, lastSolvedDay: "2026-10-03")
        let b = SyncMerge.PuzzleProgress(streak: 7, longestStreak: 7, lastSolvedDay: "2026-10-03")
        XCTAssertEqual(SyncMerge.puzzle(local: a, remote: b).streak, 7)
    }

    func testLongestStreakSurvivesFromTheOlderSide() {
        let current = SyncMerge.PuzzleProgress(streak: 3, longestStreak: 3, lastSolvedDay: "2026-10-04")
        let old = SyncMerge.PuzzleProgress(streak: 1, longestStreak: 12, lastSolvedDay: "2026-08-01")
        XCTAssertEqual(SyncMerge.puzzle(local: current, remote: old).longestStreak, 12)
    }

    func testFreshInstallAdoptsRemotePuzzleProgress() {
        let remote = SyncMerge.PuzzleProgress(streak: 5, longestStreak: 9, lastSolvedDay: "2026-10-03")
        XCTAssertEqual(SyncMerge.puzzle(local: .init(streak: 0, longestStreak: 0, lastSolvedDay: ""), remote: remote), remote)
    }

    // MARK: Usage progress

    private func usage(epoch: Int = 0, streak: Int, longest: Int, liters: Double = 0, freezes: Int = 0, day: String) -> SyncMerge.UsageProgress {
        .init(epoch: epoch, streak: streak, longestStreak: longest, totalLitersSaved: liters, streakFreezes: freezes, lastEvaluatedDay: day)
    }

    func testFreshInstallAdoptsRemoteUsageAndEmptyRemoteDoesNotErase() {
        let fresh = usage(streak: 0, longest: 0, day: "")
        let real = usage(streak: 6, longest: 14, liters: 0.45, freezes: 1, day: "2026-10-03")
        XCTAssertEqual(SyncMerge.usage(local: fresh, remote: real), real)
        XCTAssertEqual(SyncMerge.usage(local: real, remote: fresh), real)
    }

    func testResetBeatsLargerStaleValuesFromEitherSide() {
        let real = usage(streak: 6, longest: 14, liters: 0.45, freezes: 1, day: "2026-10-03")
        let reset = usage(epoch: 1, streak: 0, longest: 0, day: "")
        XCTAssertEqual(SyncMerge.usage(local: real, remote: reset), reset)
        XCTAssertEqual(SyncMerge.usage(local: reset, remote: real), reset)
    }

    func testProgressAfterAResetIsAdopted() {
        let reset = usage(epoch: 1, streak: 0, longest: 0, day: "")
        let after = usage(epoch: 1, streak: 2, longest: 2, liters: 0.01, day: "2026-10-05")
        XCTAssertEqual(SyncMerge.usage(local: reset, remote: after), after)
    }

    func testTwoDevicesOnDifferentDaysMergeSymmetricallyAndIdempotently() {
        let a = usage(streak: 6, longest: 14, liters: 0.5, freezes: 1, day: "2026-10-03")
        let b = usage(streak: 7, longest: 14, liters: 0.6, freezes: 0, day: "2026-10-04")
        let merged = SyncMerge.usage(local: a, remote: b)
        XCTAssertEqual(merged.streak, 7)
        XCTAssertEqual(merged.lastEvaluatedDay, "2026-10-04")
        XCTAssertEqual(merged.totalLitersSaved, 0.6)
        XCTAssertEqual(merged.streakFreezes, 1, "never take away a freeze someone paid XP for")
        XCTAssertEqual(SyncMerge.usage(local: b, remote: a), merged)
        XCTAssertEqual(SyncMerge.usage(local: merged, remote: merged), merged, "re-merging must change nothing, or devices would re-upload forever")
    }

    // MARK: Counters and last-writer-wins

    func testCountsMergePerKeyByMaximum() {
        let merged = SyncMerge.counts(local: ["a": 5, "b": 1], remote: ["a": 3, "c": 9])
        XCTAssertEqual(merged, ["a": 5, "b": 1, "c": 9])
        XCTAssertEqual(SyncMerge.counts(local: merged, remote: merged), merged)
    }

    func testLastWriterWins() {
        let never = SyncMerge.neverEdited
        let early = Date(timeIntervalSince1970: 1000), late = Date(timeIntervalSince1970: 2000)
        XCTAssertTrue(SyncMerge.adoptsRemote(localEditedAt: never, remoteEditedAt: never), "a fresh install restores from iCloud")
        XCTAssertTrue(SyncMerge.adoptsRemote(localEditedAt: early, remoteEditedAt: late))
        XCTAssertFalse(SyncMerge.adoptsRemote(localEditedAt: late, remoteEditedAt: early), "a newer local edit survives a stale remote")
        XCTAssertTrue(SyncMerge.adoptsRemote(localEditedAt: early, remoteEditedAt: early), "ties adopt remote so devices don't ping-pong")
    }

    func testDevicesConvergeOnTheNewestEdit() {
        var a = (value: "A", at: Date(timeIntervalSince1970: 1000))
        var b = (value: "B", at: Date(timeIntervalSince1970: 2000))
        for _ in 0..<4 {
            if SyncMerge.adoptsRemote(localEditedAt: a.at, remoteEditedAt: b.at) { a = b }
            if SyncMerge.adoptsRemote(localEditedAt: b.at, remoteEditedAt: a.at) { b = a }
        }
        XCTAssertEqual(a.value, "B")
        XCTAssertEqual(b.value, "B")
    }
}
