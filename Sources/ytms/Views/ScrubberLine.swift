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
    nonisolated static let width: CGFloat = 3   // `visualEffect` reads it off the main actor
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Capsule()
            .fill(colorScheme == .dark ? .white : .black)   // on glass `.primary` lets the line show through
            .frame(width: Self.width, height: 12)
    }
}
