import SwiftUI
import UserNotifications

@main
struct OdinApp: App {
    @StateObject private var usageStore = UsageStore()
    @StateObject private var activityStore = ActivityStore()
    @StateObject private var focusSessionStore = FocusSessionStore()
    @StateObject private var challengeStore = ChallengeStore()
    @StateObject private var journalStore = JournalStore()
    @StateObject private var profileStore = UserProfileStore()
    @StateObject private var puzzleStore = PuzzleStore()
    @StateObject private var xpStore = XPStore()
    @StateObject private var dailyQuestStore = DailyQuestStore()
    @StateObject private var reviewStore = ReviewStore()
    @StateObject private var appBlockingService = AppBlockingService()
    @StateObject private var assessmentStore = AssessmentStore()
    @StateObject private var tabRouter = TabRouter()
    @StateObject private var focusScheduleStore = FocusScheduleStore()
    @StateObject private var cloudSyncService = CloudSyncService()
    @StateObject private var reminderStore = ReminderStore()
    @StateObject private var contentService = ContentService()
    @StateObject private var readingProgress = ReadingProgress()
    @StateObject private var followUpStore = FollowUpStore()
    @StateObject private var scoreLogStore = ScoreLogStore()

    init() {
        Analytics.start()
        // Before any UI exists, so a tap on a reminder that launches the app isn't missed.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(usageStore)
                .environmentObject(activityStore)
                .environmentObject(focusSessionStore)
                .environmentObject(challengeStore)
                .environmentObject(journalStore)
                .environmentObject(profileStore)
                .environmentObject(puzzleStore)
                .environmentObject(xpStore)
                .environmentObject(dailyQuestStore)
                .environmentObject(reviewStore)
                .environmentObject(appBlockingService)
                .environmentObject(assessmentStore)
                .environmentObject(tabRouter)
                .environmentObject(focusScheduleStore)
                .environmentObject(cloudSyncService)
                .environmentObject(reminderStore)
                .environmentObject(contentService)
                .environmentObject(readingProgress)
                .environmentObject(followUpStore)
                .environmentObject(scoreLogStore)
                .preferredColorScheme(.dark)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                // Full rollout per the approved CloudKit plan — every store registers its
                // record type(s) before start() so no early sync event arrives before the
                // adapter exists. Stores with two shapes (a growing list + fixed-ID scalar
                // state) register once per record type against the same adapter instance.
                .task {
                    NotificationRouter.shared.attach(tabRouter)
                    await contentService.refreshIfNeeded()
                    cloudSyncService.register(journalStore, recordType: JournalEntry.cloudRecordType)
                    journalStore.cloudSync = cloudSyncService

                    cloudSyncService.register(activityStore, recordType: ActivityEvent.cloudRecordType)
                    cloudSyncService.register(activityStore, recordType: ActivityStore.countsRecordType)
                    activityStore.cloudSync = cloudSyncService

                    cloudSyncService.register(focusSessionStore, recordType: FocusSessionRecord.cloudRecordType)
                    focusSessionStore.cloudSync = cloudSyncService

                    cloudSyncService.register(xpStore, recordType: XPAward.cloudRecordType)
                    cloudSyncService.register(xpStore, recordType: XPStore.xpStateRecordType)
                    xpStore.cloudSync = cloudSyncService

                    cloudSyncService.register(assessmentStore, recordType: AssessmentResult.cloudRecordType)
                    assessmentStore.cloudSync = cloudSyncService

                    cloudSyncService.register(usageStore, recordType: DayRecord.cloudRecordType)
                    cloudSyncService.register(usageStore, recordType: UsageStore.usageStateRecordType)
                    usageStore.cloudSync = cloudSyncService

                    cloudSyncService.register(challengeStore, recordType: AcceptedChallenge.cloudRecordType)
                    challengeStore.cloudSync = cloudSyncService

                    cloudSyncService.register(profileStore, recordType: UserProfileStore.cloudRecordType)
                    profileStore.cloudSync = cloudSyncService

                    cloudSyncService.register(focusScheduleStore, recordType: FocusScheduleStore.cloudRecordType)
                    focusScheduleStore.cloudSync = cloudSyncService

                    cloudSyncService.register(puzzleStore, recordType: PuzzleStore.cloudRecordType)
                    puzzleStore.cloudSync = cloudSyncService

                    cloudSyncService.register(scoreLogStore, recordType: ScoreLogStore.cloudRecordType)
                    scoreLogStore.cloudSync = cloudSyncService

                    cloudSyncService.start()
                    await reminderStore.rescheduleAll()
                }
        }
    }
}
