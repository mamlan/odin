import SwiftUI

// A button pinned to the bottom of a screen, above the home indicator, while the content above it
// scrolls — used for the one action a screen is about ("Start", "End session") so it never sits
// somewhere down a long page.
extension View {
    func bottomActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            bar()
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(AppTheme.background.opacity(0.96).ignoresSafeArea(edges: .bottom))
        }
    }
}
