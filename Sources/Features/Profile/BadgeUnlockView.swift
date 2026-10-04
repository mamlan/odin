import SwiftUI

// Presented as a full-screen cover the moment a badge's isUnlocked flips true — wiring that
// detection up (diffing BadgeCatalog.all before/after each UsageStore mutation) belongs to
// whatever owns the store lifecycle, not this view. This is just the celebration screen itself.
struct BadgeUnlockView: View {
    let badge: BadgeDefinition
    var onClaim: () -> Void
    var onShare: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            Text("You've just earned\na new badge!")
                .font(.system(size: 17, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(AppTheme.textPrimary)

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(AppTheme.accentGreenDim)
                        .frame(width: 70, height: 70)
                    Image(systemName: badge.iconName)
                        .font(.system(size: 30))
                        .foregroundStyle(AppTheme.accentGreen)
                }

                VStack(spacing: 4) {
                    Text(badge.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(badge.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                Button(action: onClaim) {
                    Text("Claim reward")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.onAccentGreen)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppTheme.accentGreen)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
            .cardStyle(greenTinted: true)

            Button(action: onShare) {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share")
                }
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(24)
        .screenBackground()
    }
}

#Preview {
    BadgeUnlockView(
        badge: BadgeCatalog.all[2],
        onClaim: {},
        onShare: {}
    )
}
