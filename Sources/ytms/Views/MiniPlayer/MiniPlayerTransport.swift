import SwiftUI

/// Previous, Play and Next over the mini player's cover.
struct MiniPlayerTransport: View {
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 16) {
            Button("Previous", systemImage: "backward.fill", action: player.previous)
                .font(.system(size: 22))
            Button(player.isPlaying ? "Pause" : "Play",
                   systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                   action: player.togglePlay)
                .font(.system(size: 32))
                .contentTransition(.symbolEffect(.replace))
                .buttonStyle(GlyphButtonStyle(size: 56))
            Button("Next", systemImage: "forward.fill", action: player.next)
                .font(.system(size: 22))
        }
        .buttonStyle(GlyphButtonStyle(size: 40))
        .disabled(player.current == nil)
    }
}
