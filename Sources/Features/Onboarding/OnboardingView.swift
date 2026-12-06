import SwiftUI
import FamilyControls

// Onboarding sequence (see the supplied mockups): welcome -> what to improve -> how you use AI ->
// the Think First idea -> the Think tab -> AI apps -> focus windows -> daily goal -> Screen Time
// permission -> notification permission -> a first real thinking exercise -> completion -> recap.
//
// Philosophy carried through the copy and flow: AI is a tool, nothing here judges how someone uses
// it, everything is skippable and changeable later, each permission is explained before its system
// dialog, and the first meaningful action is the user writing their own thought.
private enum OnboardingStep: Int, CaseIterable {
    case welcome, motivation, aiUsage, thinkFirst, thinkTab
    case aiApps, focus, dailyGoal
    case screenTime, notifications
    case firstPrompt, currentThought, completion, final

    var isSkippable: Bool {
        switch self {
        case .motivation, .aiUsage, .aiApps, .focus, .dailyGoal: return true
        default: return false
        }
    }

    // Vertically centered "moment" screens, versus top-aligned form screens.
    var isCentered: Bool {
        self == .welcome || self == .completion || self == .final
    }

    static let progressGroupCount = 5

    var analyticsName: String { String(describing: self) }

    var progressGroup: Int {
        switch self {
        case .welcome, .motivation, .aiUsage: return 0
        case .thinkFirst, .thinkTab: return 1
        case .aiApps, .focus, .dailyGoal: return 2
        case .screenTime, .notifications: return 3
        case .firstPrompt, .currentThought, .completion, .final: return 4
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var journalStore: JournalStore
    @EnvironmentObject private var assessmentStore: AssessmentStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @EnvironmentObject private var scheduleStore: FocusScheduleStore
    @EnvironmentObject private var router: TabRouter
    @EnvironmentObject private var reminders: ReminderStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: OnboardingStep = .welcome
    // Which edge new screens enter from: trailing going forward, leading going back.
    @State private var direction: Edge = .trailing

    @State private var focusPreset: FocusPreset?
    @State private var customStart = OnboardingView.time(hour: 9)
    @State private var customEnd = OnboardingView.time(hour: 17)
    @State private var goalChosen = false

    @State private var showingAppPicker = false
    @State private var screenTimeDenied = false
    @State private var isRequestingScreenTime = false

    @State private var firstQuestion = ""
    @State private var currentThought = ""

    private static let minimumThoughtLength = 30
    private static let contentTopPadding: CGFloat = 14
    private static let contentBottomPadding: CGFloat = 20
    private static var contentVerticalPadding: CGFloat { contentTopPadding + contentBottomPadding }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            stepContainer
            bottomBar
        }
        .screenBackground()
        .preferredColorScheme(.dark)
        .familyActivityPicker(isPresented: $showingAppPicker, selection: $appBlockingService.selection)
        .onChange(of: showingAppPicker) { _, isShowing in
            guard !isShowing, step == .screenTime else { return }
            finishScreenTimeSetup()
        }
        .onChange(of: step) { _, newStep in
            Analytics.track(.onboardingStepViewed, ["step": newStep.analyticsName])
        }
        .onAppear {
            Analytics.track(.onboardingStepViewed, ["step": step.analyticsName])
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            Button(action: back) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Back")
                        .scaledFont(size: 15)
                }
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.vertical, 8)
                .padding(.trailing, 12)
            }
            .buttonStyle(.plain)
            .opacity(step == .welcome ? 0 : 1)
            .disabled(step == .welcome)

            Spacer()

            Button("Skip", action: skip)
                .scaledFont(size: 15)
                .foregroundStyle(AppTheme.textTertiary)
                .buttonStyle(.plain)
                .padding(.vertical, 8)
                .padding(.leading, 12)
                .opacity(step.isSkippable ? 1 : 0)
                .disabled(!step.isSkippable)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .frame(height: 44)
    }

    private var stepContainer: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                stepContent
                    .environment(\.onboardingContentHeight, max(0, geometry.size.height - Self.contentVerticalPadding))
                    .padding(.horizontal, 24)
                    .padding(.top, Self.contentTopPadding)
                    .padding(.bottom, Self.contentBottomPadding)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: geometry.size.height,
                        alignment: step.isCentered ? .center : .top
                    )
            }
            .scrollDismissesKeyboard(.interactively)
            .id(step)
            .transition(screenTransition)
        }
        .clipped()
    }

    private var screenTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let exit: Edge = direction == .trailing ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: direction).combined(with: .opacity),
            removal: .move(edge: exit).combined(with: .opacity)
        )
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            bottomButtons
            OnboardingProgressDots(current: step.progressGroup, count: OnboardingStep.progressGroupCount)
                .padding(.top, 2)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var bottomButtons: some View {
        switch step {
        case .welcome:
            OnboardingPrimaryButton(title: "Get Started", action: next)
            #if DEBUG
            Button("Try with demo data", action: loadDemoDataAndFinish)
                .scaledFont(size: 13)
                .foregroundStyle(AppTheme.textTertiary)
                .buttonStyle(.plain)
            #endif

        case .focus:
            OnboardingPrimaryButton(title: "Continue", isEnabled: !focusCustomIsInvalid) {
                commitFocus()
                next()
            }

        case .screenTime:
            if screenTimeDenied {
                OnboardingPrimaryButton(title: "Continue", action: next)
            } else {
                OnboardingPrimaryButton(title: "Allow Access", showsArrow: false, isEnabled: !isRequestingScreenTime, action: requestScreenTime)
                OnboardingSecondaryButton(title: "Not now", action: next)
            }

        case .notifications:
            OnboardingPrimaryButton(title: "Allow Notifications", showsArrow: false) {
                Task {
                    let granted = await reminders.enableDefaults()
                    Analytics.track(.permissionResult, ["permission": "notifications", "granted": granted])
                    next()
                }
            }
            OnboardingSecondaryButton(title: "Not now", action: next)

        case .firstPrompt:
            OnboardingPrimaryButton(title: "Continue", isEnabled: isThoughtReady(firstQuestion), action: next)

        case .currentThought:
            OnboardingPrimaryButton(title: "Continue", isEnabled: isThoughtReady(currentThought), action: next)

        case .completion:
            OnboardingPrimaryButton(title: "Enter Think", action: next)

        case .final:
            OnboardingPrimaryButton(title: "Start Your Journey", action: finish)

        default:
            OnboardingPrimaryButton(title: "Continue", action: next)
        }
    }

    // MARK: Steps

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .welcome:
            OnboardingWelcomeStep()
        case .motivation:
            OnboardingMotivationStep()
        case .aiUsage:
            OnboardingUsageStep()
        case .thinkFirst:
            OnboardingThinkFirstStep()
        case .thinkTab:
            OnboardingThinkTabStep()
        case .aiApps:
            OnboardingAppsStep()
        case .focus:
            OnboardingFocusStep(preset: $focusPreset, customStart: $customStart, customEnd: $customEnd)
        case .dailyGoal:
            OnboardingGoalStep(goalChosen: $goalChosen)
        case .screenTime:
            OnboardingScreenTimeStep(denied: screenTimeDenied)
        case .notifications:
            OnboardingNotificationsStep()
        case .firstPrompt:
            OnboardingPromptStep(
                title: "Let\u{2019}s try it.",
                subtitle: "Don\u{2019}t use AI for this one.",
                icon: "lightbulb",
                question: "What\u{2019}s something you\u{2019}ve been trying to figure out lately?",
                placeholder: "Type your thoughts here\u{2026}",
                minimumLength: Self.minimumThoughtLength,
                text: $firstQuestion
            )
        case .currentThought:
            OnboardingPromptStep(
                title: "Now, what do you currently think?",
                subtitle: "Be honest with yourself.",
                icon: "brain.head.profile",
                question: "What do you think the answer might be?",
                placeholder: "Type your thoughts here\u{2026}",
                minimumLength: Self.minimumThoughtLength,
                text: $currentThought
            )
        case .completion:
            OnboardingCompletionStep()
        case .final:
            OnboardingFinalStep(items: finalItems)
        }
    }

    // MARK: Navigation

    private func next() {
        guard let target = OnboardingStep(rawValue: step.rawValue + 1) else { return }
        go(to: target)
    }

    private func back() {
        guard let target = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        go(to: target)
    }

    private func skip() {
        Analytics.track(.onboardingStepSkipped, ["step": step.analyticsName])
        next()
    }

    // The direction is set first and the step change deferred one runloop turn: a removal
    // transition is read from the outgoing view's last render, so changing both in the same pass
    // would make the old screen leave the wrong way when going back.
    private func go(to target: OnboardingStep) {
        guard target != step else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        direction = target.rawValue > step.rawValue ? .trailing : .leading
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.15 : 0.32)) { step = target }
        }
    }

    // MARK: Focus

    private var focusCustomIsInvalid: Bool {
        guard focusPreset == .custom else { return false }
        return !(focusPreset?.schedule(customStart: customStart, customEnd: customEnd)?.isValid ?? true)
    }

    // Written when leaving the Focus screen via Continue, not live — so skipping, or picking
    // "I'll decide later", leaves Focus exactly as it was.
    private func commitFocus() {
        guard let preset = focusPreset else { return }
        if let schedule = preset.schedule(customStart: customStart, customEnd: customEnd) {
            scheduleStore.schedule = schedule
        } else {
            scheduleStore.schedule.isEnabled = false
        }
    }

    // MARK: Screen Time

    private func requestScreenTime() {
        guard !isRequestingScreenTime else { return }
        isRequestingScreenTime = true
        Task {
            await appBlockingService.requestAuthorization()
            isRequestingScreenTime = false
            Analytics.track(.permissionResult, ["permission": "screen_time", "granted": appBlockingService.isAuthorized])
            if appBlockingService.isAuthorized {
                // Authorization alone shields nothing — the system picker is how the person
                // chooses which apps; its dismissal (onChange above) continues the flow.
                showingAppPicker = true
            } else {
                withAnimation { screenTimeDenied = true }
            }
        }
    }

    private func finishScreenTimeSetup() {
        appBlockingService.applyFocusSchedule(scheduleStore.schedule)
        next()
    }

    // MARK: First thought

    private func isThoughtReady(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count >= Self.minimumThoughtLength
    }

    // The first exercise isn't thrown away: it becomes the first Journal entry, so arriving in
    // Think already has something of the user's own in it.
    private func saveFirstThought() {
        let question = firstQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let thought = currentThought.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty || !thought.isEmpty else { return }
        var body = ""
        if !question.isEmpty { body += "What I\u{2019}ve been trying to figure out:\n\(question)" }
        if !thought.isEmpty {
            if !body.isEmpty { body += "\n\n" }
            body += "What I currently think:\n\(thought)"
        }
        journalStore.add(title: JournalEntry.firstThoughtTitle, body: body, category: .reflections)
    }

    // MARK: Finish

    private var finalItems: [OnboardingFinalStep.Item] {
        [
            .init(id: "goals", title: "Personalized to your goals", done: !profile.motivations.isEmpty || !profile.aiUsageStyles.isEmpty),
            .init(id: "apps", title: "AI apps monitored", done: appBlockingService.isAuthorized && appBlockingService.hasSelection),
            .init(id: "focus", title: "Focus periods set", done: scheduleStore.schedule.isEnabled),
            .init(id: "goal", title: "Daily goal selected", done: goalChosen),
        ]
    }

    // Opens on Think (the "Enter Think" promise). Starting a measurement week rather than asking
    // for a daily message limit: the new flow deliberately never asks the user to quantify or cap
    // their AI use up front, so limits stay off for 7 days while a real baseline is measured, and
    // completing it is also what dismisses this screen (RootTabView watches hasCompletedOnboarding).
    private func finish() {
        Analytics.track(.onboardingCompleted, [
            "motivations": profile.motivations.count,
            "ai_apps_selected": profile.selectedSiteIds.count,
            "focus_schedule_set": scheduleStore.schedule.isEnabled,
            "goal_chosen": goalChosen,
            "screen_time_ready": appBlockingService.isAuthorized && appBlockingService.hasSelection,
        ])
        saveFirstThought()
        router.selectedTab = .think
        usageStore.startMeasurementWeek()
    }

    // Skips the rest of onboarding entirely and drops straight into a populated app — for trying
    // Odin out or taking screenshots without living with it for two weeks first.
    // usageStore.seedDemoData marks onboarding complete on its own, same as completeOnboarding().
    private func loadDemoDataAndFinish() {
        Analytics.track(.onboardingDemoLoaded)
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

    private static func time(hour: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
    }
}

#Preview {
    OnboardingView()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(XPStore())
        .environmentObject(JournalStore())
        .environmentObject(AssessmentStore())
        .environmentObject(UserProfileStore())
        .environmentObject(AppBlockingService())
        .environmentObject(FocusScheduleStore())
        .environmentObject(TabRouter())
        .environmentObject(ReminderStore())
}
