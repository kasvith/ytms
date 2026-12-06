import SwiftUI
import YTMKit

/// Timed lyrics, as in the design: the line being sung white and held in the middle, the others
/// dimmed and blurred the further they are from it. A click on a line plays the song from it.
struct SyncedLyrics: View {
    let lyrics: Lyrics
    /// The line being sung; nil before the first.
    let current: Int?
    let textSize: LyricsTextSize
    @State private var position = ScrollPosition(idType: Int.self)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Before the first line starts, it's where the eye waits.
        let focus = current ?? 0
        ScrollView {
            VStack(alignment: .leading, spacing: textSize.scaled(16)) {
                // Room above the first line and below the last, so each can sit in the middle.
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height / 2 }
                ForEach(lyrics.lines.enumerated(), id: \.offset) { n, line in
                    SyncedLyricLine(line: line, isCurrent: n == current, distance: abs(n - focus),
                                    textSize: textSize)
                }
                if let source = lyrics.source {
                    LyricsSource(source: source)
                }
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height / 2 }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 24)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: current)
        }
        .scrollIndicators(.never)   // it scrolls itself, as the song goes
        .scrollPosition($position, anchor: .center)
        .onChange(of: current, initial: true) { old, new in follow(animated: old != new) }
    }

    /// Centres the line being sung: in one step on showing, smoothly as the song moves on.
    private func follow(animated: Bool) {
        withAnimation(animated && !reduceMotion ? .smooth(duration: 0.6) : nil) {
            position.scrollTo(id: current ?? 0, anchor: .center)
        }
    }
}
