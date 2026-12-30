import SwiftUI

/// SongScrubber's line, as in the system's video player: a thin track, played in the secondary style and
/// the rest quaternary, and a slim playhead standing across it at the play head.
struct ScrubberLine: View {
    let fraction: Double

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay(alignment: .leading) {
                Rectangle().fill(.secondary).scaleEffect(x: fraction, anchor: .leading)
            }
            .frame(height: 3)
            .clipShape(.capsule)
            .overlay(alignment: .leading) {
                Playhead()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .visualEffect { content, proxy in
                        content.offset(x: (proxy.size.width - Playhead.width) * fraction)
                    }
            }
            .frame(maxHeight: .infinity)
    }
}

/// Where the song is, across the line of each player that can be dragged along.
struct Playhead: View {
    static let width: CGFloat = 3

    var body: some View {
        Capsule()
            .fill(Color.primary)   // not a shade of the line's own color: that would hide it
            .frame(width: Self.width, height: 12)
    }
}
