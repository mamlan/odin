import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var versionString: String {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(shortVersion) (\(build))"
    }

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
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }
}

#Preview {
    NavigationStack {
        AboutView()
    }
}
