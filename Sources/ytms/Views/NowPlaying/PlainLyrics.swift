import SwiftUI
import YTMKit

/// Untimed lyrics: every line alike, nothing to follow.
struct PlainLyrics: View {
    let lyrics: Lyrics
    let textSize: LyricsTextSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: textSize.scaled(16)) {
                ForEach(lyrics.lines.enumerated(), id: \.offset) { _, line in
                    // The empty line between verses: a little more room, not a whole line's.
                    Text(line.text).frame(height: line.text.isEmpty ? textSize.scaled(8) : nil)
                }
                .font(.system(size: textSize.points, weight: .bold))
                .lineSpacing(textSize.scaled(6))
                if let source = lyrics.source {
                    LyricsSource(source: source)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
        }
    }
}
