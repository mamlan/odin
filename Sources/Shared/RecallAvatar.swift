import SwiftUI

// The little bird that asks the "Remember this?" question on Home. A gentle bob and a few
// "thinking" dots make the card feel like someone is asking, not like a list row. Both stop (and
// sit still) when the person has Reduce Motion turned on.
struct RecallAvatar: View {
    var size: CGFloat = 54
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifted = false

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [AppTheme.accentGreen.opacity(0.30), AppTheme.accentGreenDim],
                    center: .topLeading,
                    startRadius: 2,
                    endRadius: size
                ))
            Circle()
                .stroke(AppTheme.borderGreenTinted, lineWidth: 1)
            // The symbol faces right, toward the speech bubble beside it.
            Image(systemName: "bird.fill")
                .font(.system(size: size * 0.46))
                .foregroundStyle(AppTheme.accentGreen)
                .offset(y: lifted ? -1.5 : 1.5)
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: lifted)
        .onAppear { if !reduceMotion { lifted = true } }
        .accessibilityHidden(true)
    }
}

// Three dots that light up in turn, like a message being thought out.
struct ThinkingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: reduceMotion)) { context in
            let step = Int(context.date.timeIntervalSinceReferenceDate / 0.45) % 3
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(AppTheme.accentGreen)
                        .frame(width: 5, height: 5)
                        .opacity(reduceMotion || index == step ? 1 : 0.3)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
