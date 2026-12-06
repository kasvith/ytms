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
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(page.shelves) { RelatedShelf(shelf: $0) }
                    if let about = page.about {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("About the artist").font(.headline)
                            Text(about).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(14)
            }
        }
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
