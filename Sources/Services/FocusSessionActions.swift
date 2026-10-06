import Foundation

// The steps around a focus session that every screen needs to do identically — start one, finish
// one, ask for AI access — in one place instead of copied into each screen. (They had drifted:
// each screen did a slightly different subset.)
//
// Both kinds of session block the AI apps while they run:
//   - Deep Work (.timer): uninterrupted focus time of a chosen length.
//   - Think First (.thinkFirst): a short, guided think-time. Finishing it — not stopping early —
//     earns the chance to open AI for a short window (see openAIAccess).
@MainActor
enum FocusSessionActions {
    static func start(
        kind: FocusSessionKind,
        reason: FocusReason,
        category: ActivityCategory?,
        minutes: Int,
        focusSessionStore: FocusSessionStore,
        appBlockingService: AppBlockingService
    ) {
        focusSessionStore.start(reason: reason, category: category, durationMinutes: minutes, kind: kind)
        guard let session = focusSessionStore.activeSession else { return }
        appBlockingService.beginFocusSession(until: session.endsAt)
        Task { await FocusNotificationService.scheduleEnd(at: session.endsAt, minutes: session.durationMinutes) }
    }

    /// Ends the running session now (finished or stopped early) and does everything that follows.
    @discardableResult
    static func end(
        focusSessionStore: FocusSessionStore,
        usageStore: UsageStore,
        activityStore: ActivityStore,
        challengeStore: ChallengeStore,
        xpStore: XPStore,
        appBlockingService: AppBlockingService
    ) -> FocusSessionRecord? {
        FocusNotificationService.cancel()
        guard let finished = focusSessionStore.end() else { return nil }
        complete(finished, usageStore: usageStore, activityStore: activityStore, challengeStore: challengeStore, xpStore: xpStore, appBlockingService: appBlockingService)
        return finished
    }

    /// Everything that follows a session ending — also used when a session ran out while the app
    /// was closed and is only noticed on the next launch.
    static func complete(
        _ finished: FocusSessionRecord,
        usageStore: UsageStore,
        activityStore: ActivityStore,
        challengeStore: ChallengeStore,
        xpStore: XPStore,
        appBlockingService: AppBlockingService
    ) {
        switch finished.kind {
        case .thinkFirst:
            activityStore.logFocusSessionCompleted(reason: finished.reason, minutes: finished.actualMinutes, category: finished.category)
        case .timer:
            activityStore.logDeepWorkCompleted(minutes: finished.actualMinutes, category: finished.category)
        }
        xpStore.award(max(5, finished.actualMinutes / 2), reason: finished.kind == .thinkFirst ? "Think First session" : "Focus timer")
        appBlockingService.endFocusSession()
        challengeStore.checkForCompletions(usageStore: usageStore, activityStore: activityStore, xpStore: xpStore)
    }

    // MARK: AI access

    static func accessDecision(usageStore: UsageStore, appBlockingService: AppBlockingService) -> AIAccessGate.Decision {
        AIAccessGate.decision(
            budgetUsedUp: usageStore.remaining <= 0 || appBlockingService.isBudgetUsedUp,
            overridesRemaining: usageStore.overridesRemaining
        )
    }

    /// Opens the AI apps for a short window, counting it against today's budget (and using an
    /// override if the budget was already used up). Returns false if it didn't open — nothing is
    /// counted then.
    @discardableResult
    static func openAIAccess(usageStore: UsageStore, appBlockingService: AppBlockingService) -> Bool {
        let decision = accessDecision(usageStore: usageStore, appBlockingService: appBlockingService)
        guard decision != .exhausted else { return false }
        guard appBlockingService.grantAccessWindow() else { return false }
        if case .needsOverride = decision { usageStore.requestOverride() }
        usageStore.recordMessage(siteId: "other")
        return true
    }
}
