import SwiftUI

// The signature visual element from the reference mockup — used for Home's daily-progress hero
// and Focus's session countdown. A thick circular track + a rounded-cap progress stroke,
// deliberately just the ring: callers overlay their own centered content (a big number, a
// countdown) rather than this component owning any text, so the same ring works for very
// different center content without a special-cased API for each.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 14
    var progressColor: Color = AppTheme.accentGreen
    var trackColor: Color = AppTheme.surfaceElevated

    private var clampedProgress: Double { min(1, max(0, progress)) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(progressColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.4), value: clampedProgress)
        }
    }
}

#Preview {
    ZStack {
        ProgressRing(progress: 0.72)
            .frame(width: 200, height: 200)
        VStack(spacing: 2) {
            Text("72")
                .font(.heroNumber)
                .foregroundStyle(AppTheme.textPrimary)
            Text("Thinking Score")
                .font(.statLabel)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }
    .padding(40)
    .background(AppTheme.background)
}
