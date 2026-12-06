import SwiftUI

struct HelpSupportView: View {
    @Environment(\.dismiss) private var dismiss

    // Every answer here describes what the app really does — if behavior changes, update this.
    private let faqs: [(question: String, answer: String)] = [
        ("How is my Thinking Score calculated?", "You start at 70. A day when AI blocking is on, you journal and you stay within your AI limit (your daily limit, up to 15 openings) adds 1 point, and a puzzle or reading passage adds 0.5 each. Going over two or more days in a row costs 2 points a day. Points are harder to earn above 85 and 91. Open Profile, then Thinking Score, for the details."),
        ("What happens when I open an AI app?", "If you\u{2019}ve chosen AI apps in Odin, opening one shows a \u{201C}Think first\u{201D} screen. Tap \u{201C}Think it through\u{201D}, open Odin from the notification, pick what kind of problem it is, where you\u{2019}re stuck and what you want from the AI, and answer three questions written for it. Then your AI apps open for about 15 minutes, and afterwards Odin asks whether your guess was right and what you learned. To turn this off, open Profile, then Account, then AI Apps."),
        ("How do daily limits work?", "Your daily message limit becomes a time budget for your chosen AI apps (about 2 minutes per message). Set the limit on the Focus tab, under AI-Free Periods, and choose the apps in Profile, then Account, then AI Apps. When it\u{2019}s used up, those apps are blocked until midnight. If you really need one, think it through and use an override \u{2014} you get a couple a day. AI apps are also blocked during a focus session."),
        ("How do focus sessions work?", "On the Focus tab, pick a length and, if you like, what you\u{2019}re working on, then start. Your AI apps stay blocked until the timer ends. Finish the whole session and, if you still need AI, you can open your AI apps for about 15 minutes."),
        ("Can I get my streak back after missing a day?", "A streak freeze forgives one missed or over-limit day. You can hold up to two at once \u{2014} buy them with XP on the Focus tab, under AI-Free Periods."),
        ("Does Odin see what I do in AI apps?", "No. Odin can\u{2019}t see inside other apps. Apple\u{2019}s Screen Time lets it pause the apps you pick once your budget is reached, without telling it which apps you open or what you do in them. AI use you log yourself is stored on your device."),
        ("Where is my data stored?", "On your device, and in your own private iCloud so it carries over to a new phone. Your journal and anything you type is never sent to us. Open Profile, then Privacy, for details."),
        ("What if I\u{2019}m offline or signed out of iCloud?", "Odin works exactly the same \u{2014} everything is saved on your device and syncs by itself once you\u{2019}re back online or signed in. If syncing needs your attention, an iCloud row appears in Profile, under Account."),
        ("Why are the water numbers estimates?", "Nobody can measure a model\u{2019}s water use from a phone, and published figures vary widely. Odin uses a rough average and says so wherever it shows the number."),
        ("How do I change or turn off reminders?", "Open Profile, then Account, then Notifications. Each reminder can be switched on or off and moved to a time that suits you."),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(faqs, id: \.question) { faq in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(faq.question)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(faq.answer)
                            .font(.appCaption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }

                if let email = AppConfig.supportEmail, let url = supportURL(email: email) {
                    Link(destination: url) {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(AppTheme.accentGreenDim)
                                    .frame(width: 36, height: 36)
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 15))
                                    .foregroundStyle(AppTheme.accentGreen)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Contact support")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(email)
                                    .font(.appCaption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                    }
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Help & Support")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    // Pre-fills the app version so support requests arrive with it.
    private func supportURL(email: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [URLQueryItem(name: "subject", value: "Odin support (\(AppConfig.versionString))")]
        return components.url
    }
}

#Preview {
    NavigationStack {
        HelpSupportView()
    }
}
