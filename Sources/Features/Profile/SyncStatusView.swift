import SwiftUI
import UIKit

// What each sync state means to a person. The tone throughout is calm and reassuring: sync is a
// convenience on top of an app that works fully on its own, so being offline or signed out is never
// framed as an error and nothing here ever interrupts the user.
extension CloudSyncService.Status {
    var iconName: String {
        switch self {
        case .starting: return "icloud"
        case .syncing: return "arrow.triangle.2.circlepath.icloud"
        case .upToDate: return "checkmark.icloud"
        case .offline, .noAccount, .restricted: return "icloud.slash"
        case .quotaExceeded, .failed: return "exclamationmark.icloud"
        }
    }

    var title: String {
        switch self {
        case .starting: return "Getting ready"
        case .syncing: return "Syncing\u{2026}"
        case .upToDate: return "Up to date"
        case .offline: return "Waiting for a connection"
        case .noAccount: return "Signed out of iCloud"
        case .restricted: return "iCloud isn\u{2019}t available"
        case .quotaExceeded: return "iCloud storage is full"
        case .failed: return "Sync hit a problem"
        }
    }

    /// Short line for the Profile row.
    var summary: String {
        switch self {
        case .starting: return "Getting ready"
        case .syncing: return "Syncing\u{2026}"
        case .upToDate: return "Up to date"
        case .offline: return "Waiting for a connection"
        case .noAccount: return "Signed out of iCloud"
        case .restricted: return "Unavailable on this device"
        case .quotaExceeded: return "iCloud storage is full"
        case .failed: return "Needs attention"
        }
    }

    var explanation: String {
        switch self {
        case .starting:
            return "Rethink will start syncing in a moment."
        case .syncing:
            return "Sending your latest changes and checking for new ones."
        case .upToDate:
            return "Your journal and progress are backed up to your private iCloud and available on your other devices."
        case .offline:
            return "Nothing is lost. Changes are saved on this device and sync on their own once you\u{2019}re back online."
        case .noAccount:
            return "Rethink works fully without it \u{2014} everything stays on this device. Sign in to iCloud in Settings to back it up and sync across your devices."
        case .restricted:
            return "iCloud is turned off for this device (by Screen Time or device management), so everything stays on this device."
        case .quotaExceeded:
            return "Your changes are safe on this device and will sync once there\u{2019}s room. You can free up space or upgrade in Settings \u{2192} iCloud."
        case .failed(let code):
            return "Everything is safe on this device. Try again in a little while; if it keeps happening, contact support and mention code \(code)."
        }
    }
}

struct SyncStatusView: View {
    @EnvironmentObject private var sync: CloudSyncService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                statusCard

                if [.noAccount, .quotaExceeded, .restricted].contains(sync.status) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("Open Settings")
                            .font(.statLabel)
                            .foregroundStyle(AppTheme.accentGreen)
                    }
                    .buttonStyle(.plain)
                }

                PrimaryButton(title: sync.status == .syncing ? "Syncing\u{2026}" : "Sync now", isEnabled: sync.status != .syncing && sync.status != .noAccount && sync.status != .restricted) {
                    Task { await sync.syncNow() }
                }

                Text("Sync only ever uses your own private iCloud storage. If it\u{2019}s off, unavailable or full, Rethink keeps working normally and catches up later.")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle("iCloud Sync")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonToolbar(dismiss)
    }

    private var statusCard: some View {
        VStack(spacing: 12) {
            Image(systemName: sync.status.iconName)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(sync.status.needsAttention ? AppTheme.accentYellow : AppTheme.accentGreen)
                .symbolEffect(.pulse, isActive: sync.status == .syncing)
            Text(sync.status.title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(sync.status.explanation)
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let last = sync.lastSyncedAt {
                Text("Last synced \(last.formatted(.relative(presentation: .named)))")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .cardStyle(greenTinted: !sync.status.needsAttention)
    }
}

#Preview {
    NavigationStack {
        SyncStatusView()
            .environmentObject(CloudSyncService())
    }
}
