import SwiftUI

/// Previous, Play or Pause, Next: centred under the song, Play the biggest.
struct MenuBarTransport: View {
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 18) {
            Button("Previous", systemImage: "backward.fill", action: player.previous)
            Button(player.isPlaying ? "Pause" : "Play",
                   systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                   action: player.togglePlay)
                .font(.system(size: 22))
                .contentTransition(.symbolEffect(.replace))
            Button("Next", systemImage: "forward.fill", action: player.next)
        }
        .font(.system(size: 16))
        .labelStyle(.iconOnly)
        .buttonStyle(GlyphButtonStyle(size: 34))
        .frame(maxWidth: .infinity)
        .disabled(player.current == nil)
    }
}
