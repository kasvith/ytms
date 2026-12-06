import SwiftUI

/// The mini player: a small window that floats over other apps (Window › Mini Player, ⌥⌘M).
struct MiniPlayerView: View {
    @Environment(Player.self) private var player
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: player.current?.artworkURL?.artwork(size: 160))
                .frame(width: 64, height: 64)
                .clipShape(.rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 4) {
                Text(player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                Text(player.current?.artist ?? "ytms").font(.callout).foregroundStyle(.secondary)
                SeekBar(thickness: 3)
            }
            .lineLimit(1)
            HStack(spacing: 10) { TransportButtons() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(12)
        .frame(width: 440)
        .containerBackground(liquidGlass && !reduceTransparency ? AnyShapeStyle(.thinMaterial)
                                                                 : AnyShapeStyle(Color(nsColor: .windowBackgroundColor)),
                             for: .window)
    }
}
