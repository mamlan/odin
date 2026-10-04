import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var versionString: String { "Version \(AppConfig.versionString)" }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(AppTheme.accentGreenDim)
                            .frame(width: 72, height: 72)
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 30))
                            .foregroundStyle(AppTheme.accentGreen)
                    }
                    Text("Rethink")
                        .font(.screenTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(versionString)
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .padding(.top, 12)

                Text("Rethink helps you notice how much of your thinking you're handing off to AI, and gives you tools — focus sessions, daily limits, and a running score — to take more of it back.")
                    .font(.appBody)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .cardStyle()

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
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

private extension AboutView {
    func linkRow(_ title: String, url: URL) -> some View {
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
    NavigationStack {
        AboutView()
    }
}
