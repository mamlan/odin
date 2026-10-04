import SwiftUI

// App-icon-style squircle: solid color fill (not a dim tint), white glyph — reads as an actual
// app icon at a glance rather than a decoration, closer to the reference mockup's per-app tiles.
struct AppIconBadge: View {
    let siteId: String
    var size: CGFloat = 40

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(AISiteCatalog.accentColor(for: siteId))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: AISiteCatalog.iconName(for: siteId))
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(.white)
            )
    }
}

#Preview {
    HStack(spacing: 10) {
        ForEach(["chatgpt", "claude", "gemini", "perplexity"], id: \.self) { id in
            AppIconBadge(siteId: id)
        }
    }
    .padding()
    .background(AppTheme.background)
}
