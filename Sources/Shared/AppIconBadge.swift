import SwiftUI

// App-icon-style squircle for an AI app. Apps with a real logo (AISiteCatalog.brandImageName) show
// it on a dark badge that sits quietly on the app's dark surfaces — white marks stay legible and
// colored ones keep their brand colors. Any other app gets a solid-color squircle with a white
// glyph, so every app still reads as a distinct icon at a glance.
struct AppIconBadge: View {
    let siteId: String
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let imageName = AISiteCatalog.brandImageName(for: siteId) {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(Color.white.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .overlay(
                        Image(imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: size * 0.56, height: size * 0.56)
                    )
            } else {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(AISiteCatalog.accentColor(for: siteId))
                    .overlay(
                        Image(systemName: AISiteCatalog.iconName(for: siteId))
                            .font(.system(size: size * 0.44, weight: .semibold))
                            .foregroundStyle(.white)
                    )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)   // the app's name is always spoken by the text next to it
    }
}

#Preview {
    VStack(spacing: 14) {
        HStack(spacing: 10) {
            ForEach(["chatgpt", "claude", "gemini", "deepseek", "perplexity", "copilot", "grok"], id: \.self) { id in
                AppIconBadge(siteId: id)
            }
        }
        HStack(spacing: 10) {
            ForEach(["meta-ai", "poe", "character-ai", "mistral", "other"], id: \.self) { id in
                AppIconBadge(siteId: id)
            }
        }
    }
    .padding()
    .background(AppTheme.background)
}
