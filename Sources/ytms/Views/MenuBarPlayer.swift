import SwiftUI

/// The menu bar item's window: the song, the controls, and what's next.
struct MenuBarPlayer: View {
    @Environment(Player.self) private var player
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ArtworkView(url: player.current?.artworkURL)
                    .frame(width: 48, height: 48)
                    .clipShape(.rect(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                    Text(player.current?.artist ?? "Play something in ytms").foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            SeekBar(thickness: 3)
            HStack { TransportButtons() }.toggleStyle(.button)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .frame(maxWidth: .infinity)
            if let next = player.upNext {
                Divider()
                Text("Up next: \(next.title)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Divider()
            Button("Open ytms") {
                openWindow(id: "main")
                NSApp.activate()
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(width: 300)
    }
}
