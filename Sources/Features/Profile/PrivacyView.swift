import SwiftUI

// Plain-language description of what Odin keeps, where, and what leaves the device. The wording
// matches what the code actually does (see Analytics.swift) and the published privacy policy
// (docs/privacy.html).
struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var sharingEnabled = Analytics.isSharingEnabled
    private let analyticsAvailable = AppConfig.postHogProjectToken != nil

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Analytics only exists in a build that has a PostHog token (see AppConfig). Without
                // one nothing is sent, so there's no switch to offer. If a token is ever added,
                // the published privacy policy and PrivacyInfo.xcprivacy have to change with it.
                if analyticsAvailable {
                    Toggle(isOn: Binding(
                        get: { sharingEnabled },
                        set: { newValue in
                            sharingEnabled = newValue
                            Analytics.setSharingEnabled(newValue)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Share usage and crash data")
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Anonymous, and never what you write. Helps us find crashes and see which features get used.")
                                .font(.appCaption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accentGreen)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                } else {
                    infoCard(
                        title: "No analytics or ads",
                        body: "Odin doesn\u{2019}t send usage analytics or crash reports to us or to an analytics company, and shows no ads. If you share analytics with app developers in iPhone Settings, Apple may give us crash reports and usage statistics."
                    )
                }

                infoCard(
                    title: "What we never collect",
                    body: "Your journal entries, reflections, puzzle answers and anything else you type stay on your device (and in your private iCloud, if you\u{2019}re signed in). They are never sent to us. Odin also can\u{2019}t see what you do inside other apps."
                )
                if analyticsAvailable {
                    infoCard(
                        title: "What we do collect, if sharing is on",
                        body: "Crash reports, and simple counts like \u{201C}a journal entry was saved\u{201D} or \u{201C}a focus session ended\u{201D}, tied to a random ID for this install \u{2014} not to your name, email or Apple ID. Location is not collected."
                    )
                }
                if AppConfig.contentBaseURL != nil {
                    infoCard(
                        title: "Practice content",
                        body: "New reading passages are downloaded from a content server. The request carries nothing you\u{2019}ve written and no identifier of yours, though like any website, the server can see your IP address."
                    )
                }
                infoCard(
                    title: "iCloud",
                    body: "Your progress syncs through your own private iCloud storage so it survives a new phone. Only you can read it; we have no access."
                )

                if AppConfig.privacyPolicyURL != nil || AppConfig.termsURL != nil {
                    VStack(spacing: 10) {
                        if let url = AppConfig.privacyPolicyURL { linkRow("Privacy Policy", url: url) }
                        if let url = AppConfig.termsURL { linkRow("Terms of Use", url: url) }
                    }
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private func infoCard(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(body)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func linkRow(_ title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }
}

#Preview {
    NavigationStack { PrivacyView() }
}
