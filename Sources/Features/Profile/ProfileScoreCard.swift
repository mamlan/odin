import SwiftUI

// The green card at the top of Profile: today's Thinking Score with its trend, the four 30-day
// sub-scores, and the entry point to the Reasoning Assessment. See ProfileMetrics for what each
// number means.
struct ProfileScoreCard: View {
    let metrics: ProfileMetrics
    let assessmentTitle: String
    let onOpenScore: () -> Void
    let onAssessment: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Button(action: onOpenScore) {
                VStack(spacing: 14) {
                    scoreHeader
                    Divider().overlay(AppTheme.borderGreenTinted)
                    Text("Last 30 days")
                        .font(.appCaption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    subScores
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // One sentence instead of a dozen separate numbers and arrows.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenSummary)
            .accessibilityHint("Opens your progress")

            assessmentButton
        }
        .cardStyle(greenTinted: true)
    }

    // MARK: Spoken summary (VoiceOver)

    private var spokenSummary: String {
        func change(_ delta: Int?) -> String {
            guard let delta, delta != 0 else { return "" }
            return ", \(delta > 0 ? "up" : "down") \(abs(delta))"
        }
        func part(_ name: String, _ measure: ProfileMetrics.Measure, higherIsBetter: Bool = true) -> String {
            guard let value = measure.value else { return "\(name): no data yet" }
            return "\(name) \(value)\(change(measure.delta))"
        }
        let score = metrics.thinkingScore
        let headline = score.value.map { "Thinking score today \($0)\(change(score.delta))\(score.delta != nil ? " since yesterday" : "")" }
            ?? "Thinking score: no data yet"
        return [
            headline,
            "Over the last 30 days",
            part("Reasoning", metrics.reasoning),
            part("Reflection", metrics.reflection),
            part("Focus", metrics.focus),
            part("AI Dependence", metrics.aiDependence) + (metrics.aiDependence.value != nil ? ", lower is better" : ""),
        ].joined(separator: ". ")
    }

    // MARK: Score + trend

    private var scoreHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("THINKING SCORE")
                    .scaledFont(size: 12, weight: .semibold)
                    .tracking(1.4)
                    .foregroundStyle(AppTheme.accentGreen)
                HStack(alignment: .center, spacing: 12) {
                    Text(metrics.thinkingScore.value.map(String.init) ?? "\u{2013}")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                    dayChange
                }
            }
            Spacer(minLength: 0)
            if metrics.trend.count >= 2 {
                Sparkline(values: metrics.trend)
                    .frame(width: 130, height: 48)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.accentGreen)
        }
    }

    @ViewBuilder
    private var dayChange: some View {
        if let delta = metrics.thinkingScore.delta {
            VStack(alignment: .leading, spacing: 1) {
                if delta == 0 {
                    Text("No change")
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(AppTheme.textSecondary)
                } else {
                    HStack(spacing: 3) {
                        Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
                            .font(.system(size: 11, weight: .bold))
                        Text("\(abs(delta))")
                            .scaledFont(size: 15, weight: .semibold)
                    }
                    .foregroundStyle(delta > 0 ? AppTheme.accentGreen : AppTheme.accentYellow)
                }
                Text("since yesterday")
                    .font(.appCaption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        } else {
            Text("today")
                .font(.appCaption)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    // MARK: Sub-scores

    private var subScores: some View {
        HStack(alignment: .top, spacing: 0) {
            subScore("Reasoning", metrics.reasoning, higherIsBetter: true)
            separator
            subScore("Reflection", metrics.reflection, higherIsBetter: true)
            separator
            subScore("Focus", metrics.focus, higherIsBetter: true)
            separator
            subScore("AI Dependence", metrics.aiDependence, higherIsBetter: false)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(AppTheme.borderGreenTinted)
            .frame(width: 1, height: 44)
            .padding(.top, 4)
    }

    private func subScore(_ title: String, _ measure: ProfileMetrics.Measure, higherIsBetter: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .scaledFont(size: 11)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(measure.value.map(String.init) ?? "\u{2013}")
                .scaledFont(size: 22, weight: .semibold)
                .foregroundStyle(AppTheme.textPrimary)
            delta(measure.delta, higherIsBetter: higherIsBetter)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }

    @ViewBuilder
    private func delta(_ delta: Int?, higherIsBetter: Bool) -> some View {
        if let delta, delta != 0 {
            let improved = (delta > 0) == higherIsBetter
            HStack(spacing: 2) {
                Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
                    .font(.system(size: 9, weight: .bold))
                Text("\(abs(delta))")
                    .scaledFont(size: 12, weight: .medium)
            }
            .foregroundStyle(improved ? AppTheme.accentGreen : AppTheme.textSecondary)
        } else {
            // Keeps the columns the same height whether or not there's a change to show.
            Text(" ").scaledFont(size: 12)
        }
    }

    // MARK: Assessment

    private var assessmentButton: some View {
        Button(action: onAssessment) {
            HStack(spacing: 12) {
                Image(systemName: "scope")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(assessmentTitle)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.accentGreen)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(AppTheme.accentGreen.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AppTheme.borderGreenTinted, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// A smooth line with a soft fill underneath and a dot on the latest point. Scaled to its own
// min/max so the shape of the trend shows even when the scores barely move.
private struct Sparkline: View {
    let values: [Double]

    var body: some View {
        GeometryReader { geometry in
            let points = self.points(in: geometry.size)
            ZStack {
                fill(points, height: geometry.size.height)
                    .fill(LinearGradient(
                        colors: [AppTheme.accentGreen.opacity(0.28), AppTheme.accentGreen.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                line(points)
                    .stroke(AppTheme.accentGreen, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                if let last = points.last {
                    Circle()
                        .fill(AppTheme.accentGreen)
                        .frame(width: 7, height: 7)
                        .position(last)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count >= 2, let low = values.min(), let high = values.max() else { return [] }
        let inset: CGFloat = 5
        let span = high - low
        return values.enumerated().map { index, value in
            let x = inset + (size.width - inset * 2) * CGFloat(index) / CGFloat(values.count - 1)
            // A flat series sits mid-height rather than dividing by zero.
            let unit = span > 0 ? (value - low) / span : 0.5
            let y = size.height - inset - (size.height - inset * 2) * CGFloat(unit)
            return CGPoint(x: x, y: y)
        }
    }

    private func line(_ points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for index in 1..<points.count {
                let previous = points[index - 1]
                let current = points[index]
                let midX = (previous.x + current.x) / 2
                path.addCurve(
                    to: current,
                    control1: CGPoint(x: midX, y: previous.y),
                    control2: CGPoint(x: midX, y: current.y)
                )
            }
        }
    }

    private func fill(_ points: [CGPoint], height: CGFloat) -> Path {
        var path = line(points)
        guard let first = points.first, let last = points.last else { return path }
        path.addLine(to: CGPoint(x: last.x, y: height))
        path.addLine(to: CGPoint(x: first.x, y: height))
        path.closeSubpath()
        return path
    }
}

#Preview {
    var metrics = ProfileMetrics()
    metrics.thinkingScore = .init(value: 72, delta: 8)
    metrics.reasoning = .init(value: 78, delta: 6)
    metrics.reflection = .init(value: 65, delta: 4)
    metrics.focus = .init(value: 71, delta: 9)
    metrics.aiDependence = .init(value: 68, delta: -3)
    metrics.trend = [52, 58, 55, 63, 60, 66, 64, 70, 69, 72]
    return ProfileScoreCard(metrics: metrics, assessmentTitle: "Take Reasoning Assessment", onOpenScore: {}, onAssessment: {})
        .padding()
        .background(AppTheme.background)
}
