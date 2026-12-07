import SwiftUI
import YTMKit

/// An artist's newest video, shown big beside their Top songs.
struct LatestVideo: View {
    let video: Track
    /// The shelf it came from ("Videos", "Live performances").
    let title: String?
    let source: String
    @Environment(Player.self) private var player
    @Environment(\.playOrigin) private var origin

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Text(title).font(.system(size: 17, weight: .bold)) }
            Button(action: play) {
                CardView(item: .track(video), aspectRatio: 16 / 9)
            }
            .buttonStyle(.plain)
            .modifier(TrackActions(tracks: [video], start: video))
        }
        .frame(width: 340)
    }

    private func play() {
        TrackActions.play([video], from: video, on: player, source: source, origin: origin)
    }
}
