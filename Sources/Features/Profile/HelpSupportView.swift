import SwiftUI

struct HelpSupportView: View {
    @Environment(\.dismiss) private var dismiss

    private let faqs: [(question: String, answer: String)] = [
        ("How is my Thinking Score calculated?", "It compares minutes spent thinking independently against minutes spent using AI, today only. See the Thinking Score row for the full formula."),
        ("What happens when I hit my daily message limit?", "Your selected AI apps get shielded for the rest of the day, unless you have override messages left. Adjust limits under Focus Schedule."),
        ("Can I get my streak back after missing a day?", "A streak freeze forgives one missed or over-limit day. You can hold up to two at once — buy them with XP under Focus Schedule."),
        ("Does Rethink read what I type into AI apps?", "No. It only sees that you opened a monitored app and how long you used it — never the content of your conversations."),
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
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }

                Link(destination: URL(string: "mailto:support@rethinkapp.example")!) {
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
                            Text("support@rethinkapp.example")
                                .font(.appCaption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("Help & Support")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

#Preview {
    NavigationStack {
        HelpSupportView()
    }
}
