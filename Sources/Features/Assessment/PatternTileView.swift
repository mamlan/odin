import SwiftUI

// Renders one PatternTile — used both in the sequence row and the answer-choice grid of a
// Spatial Reasoning item, so a choice tile always looks exactly like it would in the sequence.
struct PatternTileView: View {
    let tile: PatternTile
    var size: CGFloat = 44

    var body: some View {
        Group {
            switch tile {
            case .single(let shape, let filled):
                // .resizable + .scaledToFit inside a hard frame, not .font(size:) — SF Symbols
                // like "star.fill" render wider than tall, so sizing by point size alone let the
                // glyph's actual bounding box exceed the tile.
                Image(systemName: filled ? "\(shape.symbolName).fill" : shape.symbolName)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppTheme.accentGreen)
                    .frame(width: size * 0.6, height: size * 0.6)
            case .repeated(let shape, let count):
                // Same reasoning as .single, plus the cell width itself shrinks as count grows
                // so the whole row always fits inside `size` regardless of how many icons.
                let spacing: CGFloat = 2
                let cellSize = max(4, (size - CGFloat(max(count - 1, 0)) * spacing) / CGFloat(max(count, 1)))
                HStack(spacing: spacing) {
                    ForEach(0..<count, id: \.self) { _ in
                        Image(systemName: "\(shape.symbolName).fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(AppTheme.accentGreen)
                            .frame(width: cellSize, height: cellSize)
                    }
                }
            case .blank:
                Text("?")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .frame(width: size, height: size)
        .clipped()
    }
}

#Preview {
    HStack(spacing: 12) {
        PatternTileView(tile: .single(shape: .star, filled: true))
        PatternTileView(tile: .single(shape: .square, filled: false))
        PatternTileView(tile: .repeated(shape: .circle, count: 3))
        PatternTileView(tile: .blank)
    }
    .padding()
    .background(AppTheme.background)
}
