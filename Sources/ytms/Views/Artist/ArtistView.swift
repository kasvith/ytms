import SwiftUI
import YTMKit

/// An artist's page, as in the design: their picture over a blur of their banner with Play and
/// Shuffle, Top songs beside their latest videos, then their albums, singles, videos, and who fans
/// also like.
struct ArtistView: View {
    let browseID: String
    @State private var artist: ArtistPage?
    @State private var error: String?
    @State private var columns = 6
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(\.page) private var page

    var body: some View {
        ScrollView {
            if let artist {
                // Not lazy: a page of a few shelves, as Search's. A lazy stack round the shelves' lazy grids can
                // relay itself out without end (Search did, for "argy").
                VStack(alignment: .leading, spacing: 28) {
                    ArtistHero(artist: artist, browseID: browseID)
                    HStack(alignment: .top, spacing: 28) {
                        if let top = artist.topSongs {
                            ArtistTopSongs(tracks: top, allSongs: artist.songsPlaylist, source: artist.name)
                        }
                        if let videos = artist.videos {
                            ArtistVideos(shelf: videos, source: artist.name)
                        }
                    }
                    ForEach(artist.shelves.dropFirst()) { shelf in
                        ShelfView(shelf: shelf, columns: columns)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)   // the width a lazy stack took: the columns go by it
                .padding(.horizontal, 4)
                .padding(.bottom, 24)
                .onGeometryChange(for: Int.self) { ShelfView.columns(across: $0.size.width) } action: { columns = $0 }
            }
        }
        .overlay {
            if let error {
                ContentUnavailableView("Couldn't load this artist", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if artist == nil {
                ProgressView()
            }
        }
        .navigationTitle(artist?.name ?? "")
        .environment(\.playOrigin, artist.map {
            .artist(ArtistCard(browseID: browseID, name: $0.name, subtitle: "Artist",
                               thumbnails: $0.portrait.isEmpty ? $0.banner : $0.portrait))
        })
        .task(id: browseID) { await load() }
    }

    private func load() async {
        error = nil
        do {
            artist = try await ytm.artist(browseID)
        } catch YTMError.gone {
            GonePage(player: player, account: account, page: page).leave(browseID)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

extension ArtistPage {
    /// Top songs: the page's first shelf, when it's songs.
    var topSongs: [Track]? {
        guard let first = shelves.first, first.items.allSatisfy({ $0.track != nil }) else { return nil }
        return first.items.compactMap(\.track)
    }

    /// Their first shelf of videos only ("Videos", "Live performances").
    var videos: Shelf? {
        shelves.first { $0.items.allSatisfy { $0.track?.isVideo == true } }
    }
}
