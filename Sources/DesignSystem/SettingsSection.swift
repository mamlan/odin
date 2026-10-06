import SwiftUI

// A labelled card of tappable rows (icon, title, subtitle, chevron) with hairline dividers —
// the list style shared by Profile and the Focus tab's Tools.
struct SettingsRowItem: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    var subtitleColor: Color?
    let action: () -> Void

    init(icon: String, title: String, subtitle: String, subtitleColor: Color? = nil, action: @escaping () -> Void) {
        id = title
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.subtitleColor = subtitleColor
        self.action = action
    }
}

struct SettingsSection: View {
    let title: String
    let rows: [SettingsRowItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            VStack(spacing: 0) {
                ForEach(rows) { item in
                    SettingsRow(item: item)
                    if item.id != rows.last?.id {
                        Divider()
                            .overlay(Color.white.opacity(0.07))
                            .padding(.leading, 60)
                    }
                }
            }
            .background(AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}

// The small uppercase heading above a section ("TOOLS", "RECENT SESSIONS").
struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .medium))
            .tracking(1.2)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SettingsRow: View {
    let item: SettingsRowItem

    var body: some View {
        Button(action: item.action) {
            HStack(spacing: 14) {
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(item.subtitle)
                        .font(.appCaption)
                        .foregroundStyle(item.subtitleColor ?? AppTheme.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
