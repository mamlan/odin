import SwiftUI

private struct CardBackground: ViewModifier {
    var greenTinted: Bool

    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(greenTinted ? AppTheme.surfaceGreenTinted : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(greenTinted ? AppTheme.borderGreenTinted : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(AppTheme.background.ignoresSafeArea())
            .scrollContentBackground(.hidden)
    }
}

extension View {
    func cardStyle(greenTinted: Bool = false) -> some View {
        modifier(CardBackground(greenTinted: greenTinted))
    }

    func screenBackground() -> some View {
        modifier(ScreenBackground())
    }
}
