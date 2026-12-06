import SwiftUI

/// The mini player's compact form, as in the design: a glass strip with the cover, the song, and
/// Play or Pause and Next.
struct MiniPlayerStrip: View {
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 10) {
            ArtworkView(url: player.current?.artworkURL)
                .frame(width: 40, height: 40)
                .clipShape(.rect(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 1) {
                Text(player.current?.title ?? "Nothing playing")
                    .font(.system(size: 13, weight: .semibold))
                if let artist = player.current?.artist {
                    Text(artist)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                       action: player.togglePlay)
                    .font(.system(size: 18))
                    .contentTransition(.symbolEffect(.replace))
                Button("Next", systemImage: "forward.fill", action: player.next)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(GlyphButtonStyle(size: 30))
            .disabled(player.current == nil)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
