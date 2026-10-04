import SwiftUI

struct ActivityTimelineCard: View {
    let events: [ActivityEvent]

    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's activity")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            if events.isEmpty {
                Text("Nothing logged yet today.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(events.reversed().enumerated()), id: \.element.id) { index, event in
                        row(for: event)
                        if index < events.count - 1 {
                            Divider()
                                .overlay(AppTheme.border)
                                .padding(.leading, 34)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func row(for event: ActivityEvent) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .fill(color(for: event.kind).opacity(0.16))
                    .frame(width: 26, height: 26)
                Image(systemName: event.iconName)
                    .font(.system(size: 11))
                    .foregroundStyle(color(for: event.kind))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                if let subtitle = event.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Spacer()

            Text(timeFormatter.string(from: event.timestamp))
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textTertiary)
        }
        .padding(.vertical, 8)
    }

    private func color(for kind: ActivityEvent.Kind) -> Color {
        switch kind {
        case .blocked: return AppTheme.accentRed
        case .attempted: return AppTheme.accentYellow
        case .allowed: return AppTheme.accentYellow
        case .manualSolve, .deepWorkCompleted, .focusSessionCompleted: return AppTheme.accentGreen
        }
    }
}

#Preview {
    ActivityTimelineCard(events: [
        ActivityEvent(id: UUID(), timestamp: Date(), kind: .blocked, title: "Blocked ChatGPT", subtitle: nil, iconName: "hand.raised.fill"),
        ActivityEvent(id: UUID(), timestamp: Date(), kind: .manualSolve, title: "Solved coding problem manually", subtitle: nil, iconName: "brain.head.profile", category: .programming),
    ])
    .padding()
    .background(AppTheme.background)
}
