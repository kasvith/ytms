import SwiftUI
import YTMKit

/// One timed line: white when it's being sung, else white at 40% and blurred by how far it is
/// from that one (the design's min(2, distance × 0.6) pt). Clicking it plays the song from it.
struct SyncedLyricLine: View {
    let line: Lyrics.Line
    let isCurrent: Bool
    /// Lines away from the one being sung.
    let distance: Int
    let textSize: LyricsTextSize
    var scale: CGFloat = 1
    @Environment(Player.self) private var player

    var body: some View {
        Button(action: seek) {
            // An empty line is a pause: a little room, not a whole line's.
            Text(line.text)
                .frame(height: line.text.isEmpty ? textSize.scaled(8) * scale : nil)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .font(.system(size: textSize.points * scale, weight: .bold))
        .lineSpacing(textSize.scaled(6) * scale)
        .foregroundStyle(.white.opacity(isCurrent ? 1 : 0.4))
        .blur(radius: isCurrent ? 0 : min(2, Double(distance) * 0.6))
        .accessibilityHint("Plays the song from this line")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityHidden(line.text.isEmpty)
    }

    private func seek() {
        if let start = line.start { player.seek(to: start) }
    }
}
