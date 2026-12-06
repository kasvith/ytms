import SwiftUI

/// The mini player's artwork form, as in the design: the cover fills the window, with the song, its
/// progress and five round buttons on a dark glass panel along the bottom.
struct MiniPlayerArtwork: View {
    @Environment(Player.self) private var player
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        let song = player.current
        VStack(alignment: .leading, spacing: 2) {
            title
                .font(.system(size: 13))
                .lineLimit(1)
            SeekBar(thickness: 3)   // with the 4 pt of strip either side of its line, the rows sit 6 apart
            HStack(spacing: 0) {
                LikeButton(videoID: song?.videoID)
                Spacer(minLength: 0)
                Button("Previous", systemImage: "backward.fill", action: player.previous)
                    .disabled(song == nil)
                Spacer(minLength: 0)
                Button(player.isPlaying ? "Pause" : "Play",
                       systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                       action: player.togglePlay)
                    .font(.system(size: 20))
                    .contentTransition(.symbolEffect(.replace))
                    .disabled(song == nil)
                Spacer(minLength: 0)
                Button("Next", systemImage: "forward.fill", action: player.next)
                    .disabled(song == nil)
                Spacer(minLength: 0)
                Button("Expand to Main Window", systemImage: "arrow.up.left.and.arrow.down.right", action: expand)
            }
            .font(.system(size: 14))
            .labelStyle(.iconOnly)
            .buttonStyle(GlyphButtonStyle(size: 26))
        }
        .padding(10)
        .modifier(PlayerSurface(cornerRadius: 12))
        .environment(\.colorScheme, .dark)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background {
            ArtworkView(url: song?.artworkURL?.artwork(size: 520), fallback: song?.artworkURL)
        }
        .clipped()
    }

    /// "Title · Artist", the artist lighter.
    private var title: Text {
        guard let song = player.current else { return Text("Nothing playing").fontWeight(.semibold) }
        let name = Text(verbatim: song.title).fontWeight(.semibold)
        let artist = Text(verbatim: "· \(song.artist)").foregroundStyle(.white.opacity(0.7))
        return Text("\(name) \(artist)")
    }

    /// As Music's: the main window takes over from the mini player.
    private func expand() {
        MainWindow.show(openWindow)
        dismissWindow(id: "mini")
    }
}
