import SwiftUI

/// The progress line between the time played and the time left, small and in tabular digits.
struct PlaybackTimeline: View {
    var thickness: CGFloat = 4
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 8) {
            Text(timeText(player.position))
            SeekBar(thickness: thickness)
            Text("−\(timeText(max(0, player.duration - player.position)))")
        }
        .font(.system(size: 10.5).monospacedDigit())
        .foregroundStyle(.secondary)
    }
}
