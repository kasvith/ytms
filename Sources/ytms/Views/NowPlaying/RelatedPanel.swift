import SwiftUI
import YTMKit

/// Now Playing's Related tab: songs, playlists and artists like this one, then a word about the artist.
struct RelatedPanel: View {
    let extras: SongExtras
    @Environment(Player.self) private var player

    var body: some View {
        let videoID = player.current?.videoID
        let related = extras.related(for: videoID)
        ScrollView {
            if case .success(let page?)? = related {
                VStack(alignment: .leading, spacing: 24) {   // not lazy round the shelves' lazy grids, as Search
                    ForEach(page.shelves) { RelatedShelf(shelf: $0) }
                    if let about = page.about {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("About the artist").font(.headline)
                            Text(about).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)   // the width a lazy stack took
                .padding(14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)   // the whole panel, so its messages are too
        .overlay {
            switch related {
            case .success(let page?)? where !page.shelves.isEmpty || page.about != nil:
                EmptyView()
            case .failure(let error)?:
                ContentUnavailableView("Couldn't load Related", systemImage: "wifi.exclamationmark",
                                       description: Text(error.localizedDescription))
            case nil where videoID != nil:
                ProgressView()
            default:
                ContentUnavailableView("Nothing related", systemImage: "square.grid.2x2",
                                       description: Text("Songs and artists like this one show here."))
            }
        }
        .task(id: videoID) { await extras.loadRelated(for: videoID) }
    }
}
