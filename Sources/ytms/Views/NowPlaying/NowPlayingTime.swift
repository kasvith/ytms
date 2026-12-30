import SwiftUI
import WidgetShared
import YTMKit

/// Where the song is: the seek bar, with the time gone and left under it, or LIVE. Between them the chapter playing.
struct NowPlayingTime: View {
    var scale: CGFloat = 1
    @Environment(Player.self) private var player
    @Environment(\.chapters) private var chapters
    /// Where a drag along the bar would land, in seconds: the times follow it, and the song jumps when it's let go.
    @State private var dragTo: Double?

    var body: some View {
        let at = dragTo ?? player.position
        VStack(spacing: 3) {
            NowPlayingSeekBar(scale: scale, dragTo: $dragTo)
            HStack(spacing: 12) {
                if player.isLive {
                    LiveTag(large: true)
                } else {
                    Text(timeText(at))
                }
                Spacer(minLength: 0)
                if let chapter = chapters.playing(at: player.position) { ChapterMenu(current: chapter) }
                Spacer(minLength: 0)
                if !player.isLive {
                    Text("−\(timeText(max(0, player.duration - at)))")
                }
            }
            .font(.system(size: (12 * scale).rounded()).monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}
