import SwiftUI
import YTMKit

/// An artist's latest videos beside their Top songs: the first three of their Videos, with See all
/// opening every one.
struct ArtistVideos: View {
    let shelf: Shelf
    let source: String
    @Environment(Player.self) private var player
    @Environment(\.playOrigin) private var origin
    @Environment(\.page) private var page

    var body: some View {
        let videos = shelf.items.compactMap(\.track)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(shelf.title ?? "Videos").font(.system(size: 17, weight: .bold))
                Spacer()
                if allVideos != nil {
                    Button(action: seeAll) {
                        Text("See all").font(.callout.weight(.semibold)).padding(.horizontal, 12)
                    }
                    .buttonStyle(GlyphButtonStyle(size: 28, onGlass: true))
                }
            }
            ForEach(videos.prefix(3)) { video in
                Button { play(video, in: videos) } label: { VideoRow(track: video) }
                    .buttonStyle(.plain)
                    .modifier(TrackActions(tracks: videos, start: video))
            }
        }
        .frame(width: 340)
    }

    /// The playlist (`VL…`) of all their videos.
    private var allVideos: String? {
        guard let id = shelf.seeAll?.browseID, id.hasPrefix("VL") else { return nil }
        return id
    }

    private func seeAll() {
        if let allVideos { page?.wrappedValue = .collection(allVideos) }
    }

    private func play(_ video: Track, in videos: [Track]) {
        TrackActions.play(videos, from: video, on: player, source: source, origin: origin)
    }
}
