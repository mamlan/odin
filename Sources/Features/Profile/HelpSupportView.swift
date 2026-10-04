import SwiftUI

struct HelpSupportView: View {
    @Environment(\.dismiss) private var dismiss

    // Every answer here describes what the app really does — if behavior changes, update this.
    private let faqs: [(question: String, answer: String)] = [
        ("How is my Thinking Score calculated?", "It compares the minutes you spend thinking independently with the minutes you spend using AI, today only. The Thinking Score row in Profile has the full formula."),
        ("How do daily limits work?", "Your daily message limit becomes a time budget for the AI apps you chose under AI Apps (about 2 minutes per message). When that time is used up, those apps are paused until midnight. You can still get through by explaining what you\u{2019}ve already thought, or with an override if you have any left."),
        ("Can I get my streak back after missing a day?", "A streak freeze forgives one missed or over-limit day. You can hold up to two at once \u{2014} buy them with XP in Focus Schedule."),
        ("Does Rethink see what I do in AI apps?", "No. Rethink can\u{2019}t see inside other apps. Apple\u{2019}s Screen Time lets it pause the apps you pick once your budget is reached, without telling it which apps you open or what you do in them. AI use you log yourself is stored on your device."),
        ("Where is my data stored?", "On your device, and in your own private iCloud so it carries over to a new phone. Your journal and anything you type is never sent to us. See Privacy for details."),
        ("What if I\u{2019}m offline or signed out of iCloud?", "Rethink works exactly the same \u{2014} everything is saved on your device and syncs by itself once you\u{2019}re back online or signed in. The iCloud Sync row in Profile shows where things stand."),
        ("Why are the water numbers estimates?", "Nobody can measure a model\u{2019}s water use from a phone, and published figures vary widely. Rethink uses a rough average and says so wherever it shows the number."),
        ("How do I change or turn off reminders?", "Open Notifications in Profile. Each reminder can be switched on or off and moved to a time that suits you."),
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
        components.queryItems = [URLQueryItem(name: "subject", value: "Rethink support (\(AppConfig.versionString))")]
        return components.url
    }
}

#Preview {
    NavigationStack {
        HelpSupportView()
    }
}
