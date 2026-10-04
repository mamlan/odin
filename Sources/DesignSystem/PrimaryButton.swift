import SwiftUI

// Consolidates what had become five near-identical `private func primaryButton` copies
// (SettingsView, LogAIUseSheet, ReviewSheet, FocusView, LogManualWorkSheet) into one component —
// both to stop the duplication and to guarantee every primary action in the app looks the same
// without each screen having to remember the current radius/weight/color by hand.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(title)
                    .font(.headline)
            }
            // Disabled state dims the green fill only, not the whole button uniformly — the
            // enabled state's near-black text needs full contrast against a bright fill, but that
            // same dark text at reduced opacity against a dimmed fill was nearly unreadable.
            // Disabled text switches to white instead, which stays legible at any fill opacity.
            .foregroundStyle(isEnabled ? AppTheme.onAccentGreen : AppTheme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isEnabled ? AppTheme.accentGreen : AppTheme.accentGreen.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

// Lower-emphasis counterpart — "Stay blocked," "Not now," "Cancel" — same shape, neutral fill.
struct SecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(AppTheme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 12) {
        PrimaryButton(title: "Start Thinking Session", icon: "brain.head.profile") {}
        SecondaryButton(title: "Not now") {}
    }
    .padding(24)
    .background(AppTheme.background)
}
