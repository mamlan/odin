import SwiftUI

// Manual stand-in for the extension/DeviceActivityMonitor feed (not built yet): lets you record
// an AI message by hand and exercises the real limit -> block -> override-with-reason path.
//
// The hypothesis field is the "hypothesis-first friction" feature: research discussed with the
// product owner (Anthropic's own study of junior engineers, MIT's "cognitive debt" EEG study,
// the self-explanation-effect literature) all point the same direction — the moment AI removes
// is the moment right before you ask, when articulating your own attempt would often resolve the
// question on its own. So every path that actually logs a message requires one first. "Stay
// blocked" doesn't — there's no reason to add friction to the choice not to use AI.
struct LogAIUseSheet: View {
    @EnvironmentObject private var usageStore: UsageStore
    @EnvironmentObject private var activityStore: ActivityStore
    @EnvironmentObject private var focusSessionStore: FocusSessionStore
    @EnvironmentObject private var profile: UserProfileStore
    @EnvironmentObject private var xpStore: XPStore
    @EnvironmentObject private var appBlockingService: AppBlockingService
    @Environment(\.dismiss) private var dismiss

    @State private var siteId = ""
    @State private var overrideReason: String?
    @State private var hypothesis = ""
    @FocusState private var hypothesisFieldFocused: Bool

    private static let reasons = ["Documentation lookup", "Stuck", "Debugging", "Grammar", "Other"]
    // A length/word-count floor, not real validation — same honest limitation as PuzzleStore's
    // answer matching: it can't tell a real attempt from typed-to-pass-the-gate junk, but it does
    // rule out a blank or one-word non-answer, which is the failure mode that matters most.
    private static let minimumCharacters = 15
    private static let minimumWords = 3
    private static let hypothesisCharacterLimit = 200

    private var focusReason: FocusReason? {
        focusSessionStore.isActive ? focusSessionStore.activeSession?.reason : nil
    }
    private var limitReached: Bool { focusReason == nil && usageStore.remaining <= 0 }

    private var hasValidHypothesis: Bool {
        let trimmed = hypothesis.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= Self.minimumCharacters && trimmed.split(separator: " ").count >= Self.minimumWords
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.accentGreenDim)
                                .frame(width: 56, height: 56)
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 22))
                                .foregroundStyle(AppTheme.accentGreen)
                        }
                        Text("Think first.")
                            .font(.screenTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Take a moment to think about what you really need before you open an AI app.")
                            .font(.appBody)
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Which app?")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                        VStack(spacing: 6) {
                            ForEach(profile.orderedSiteIds, id: \.self) { id in
                                optionRow(title: AISiteCatalog.displayName(for: id), selected: siteId == id) { siteId = id }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    hypothesisSection

                    if limitReached {
                        limitReachedSection
                    } else {
                        PrimaryButton(
                            title: focusReason == nil ? "Continue" : "Continue (focus session)",
                            isEnabled: hasValidHypothesis
                        ) {
                            let reason = focusReason.map { "Focus session: \($0.rawValue)" } ?? "Within daily limit"
                            record(reason: reason)
                        }
                    }
                }
                .padding(16)
            }
            .screenBackground()
            .onAppear { if siteId.isEmpty { siteId = profile.orderedSiteIds.first ?? "chatgpt" } }
            .onTapGesture { hypothesisFieldFocused = false }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var hypothesisSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("What have you tried, or what's your best guess?")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text("A sentence or two — writing it out often answers the question before you ask.")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)

            TextEditor(text: $hypothesis)
                .frame(height: 80)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(AppTheme.textPrimary)
                .font(.appBody)
                .focused($hypothesisFieldFocused)
                .onChange(of: hypothesis) { _, newValue in
                    if newValue.count > Self.hypothesisCharacterLimit {
                        hypothesis = String(newValue.prefix(Self.hypothesisCharacterLimit))
                    }
                }

            Text("\(hypothesis.count)/\(Self.hypothesisCharacterLimit)")
                .font(.system(size: 10))
                .foregroundStyle(AppTheme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .background(AppTheme.accentGreenDim)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var limitReachedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily limit reached")
                .font(.headline)
                .foregroundStyle(AppTheme.accentRed)

            SecondaryButton(title: "Stay blocked") {
                activityStore.logBlocked(siteId: siteId)
                dismiss()
            }

            if usageStore.overridesRemaining > 0 {
                Text("Or use an override (\(usageStore.overridesRemaining) left) — why do you need it?")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
                VStack(spacing: 6) {
                    ForEach(Self.reasons, id: \.self) { reason in
                        optionRow(title: reason, selected: overrideReason == reason) { overrideReason = reason }
                    }
                }
                PrimaryButton(title: "Use override", isEnabled: overrideReason != nil && hasValidHypothesis) {
                    guard let overrideReason else { return }
                    usageStore.requestOverride()
                    // If the real Screen Time shield is active, an override should actually lift
                    // it too — otherwise "use an override" would say yes in-app while iOS still
                    // physically blocks opening the app.
                    appBlockingService.extendForOverride(extraMinutes: AppBlockingService.minutesPerMessage * 5)
                    record(reason: overrideReason)
                }
            } else {
                Text("No overrides left today.")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
    }

    private func record(reason: String) {
        let trimmedHypothesis = hypothesis.trimmingCharacters(in: .whitespacesAndNewlines)
        usageStore.recordMessage(siteId: siteId)
        activityStore.logAllowed(siteId: siteId, reason: reason, hypothesis: trimmedHypothesis)
        xpStore.award(5, reason: "Explained your thinking before asking AI")
        Analytics.track(.aiUseLogged, ["site": siteId])
        dismiss()
    }

    private func optionRow(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.appBody).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(AppTheme.accentGreen)
                }
            }
            .padding(12)
            .background(selected ? AppTheme.accentGreenDim : AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    LogAIUseSheet()
        .environmentObject(UsageStore())
        .environmentObject(ActivityStore())
        .environmentObject(FocusSessionStore())
        .environmentObject(UserProfileStore())
        .environmentObject(XPStore())
        .environmentObject(AppBlockingService())
}
