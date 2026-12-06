import SwiftUI

/// A small picture of the window with the player where this style puts it, like the tiles in
/// System Settings › Appearance.
struct StyleTile: View {
    let style: PlayerStyle
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [.orange, .pink, .indigo],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Rectangle().fill(.white.opacity(0.38)).frame(width: 17)
                    Rectangle().fill(.white.opacity(0.18)).frame(height: 10).padding(.leading, 17)
                    RoundedRectangle(cornerRadius: 2).fill(.white).shadow(radius: 1, y: 1)
                        .frame(width: marker.width, height: marker.height)
                        .offset(x: marker.minX, y: marker.minY)
                }
                .frame(width: 66, height: 44)
                .clipShape(.rect(cornerRadius: 7))
                .overlay {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator),
                                      lineWidth: isSelected ? 2.5 : 1)
                }
                Text(style.title)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var marker: CGRect {
        switch style {
        case .toolbar: CGRect(x: 31, y: 2, width: 24, height: 6)
        case .bar: CGRect(x: 21, y: 34, width: 42, height: 7)
        case .sidebar: CGRect(x: 2, y: 29, width: 13, height: 13)
        }
    }
}
