import SwiftUI
import YTMKit

/// An album's or a playlist's page: its head, then its songs; a long playlist's rest loads in
/// behind the first hundred.
struct CollectionView: View {
    let browseID: String
    @State private var page: CollectionPage?
    @State private var tracks: [Track] = []
    @State private var error: String?
    @State private var selection = RowSelection<SongRow.ID>()
    @Environment(Account.self) private var account

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let page {
                    CollectionHeader(kicker: dotted(page.subtitle), title: page.title,
                                     by: page.isAlbum ? page.artists : [],
                                     art: page.thumbnails.url(atLeast: 400),
                                     summary: dotted(page.summary ?? ""), tracks: tracks, source: page.title,
                                     download: downloadItem(page))
                        .padding(.bottom, 16)
                    SongTable(tracks: tracks, source: page.title, numbered: page.isAlbum, selection: $selection)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .contentShape(.rect)
        .onTapGesture { selection.clear() }   // the page around the table, as in Finder
        .overlay {
            if let error {
                ContentUnavailableView("Couldn't load this page", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if page == nil {
                ProgressView()
            }
        }
        .navigationTitle(page?.title ?? "")
        .environment(\.playOrigin, page.map(card))
        // Again after a song is saved to it or taken out here; the old page stays up meanwhile.
        .task(id: "\(browseID) \(account.saver.revision(of: browseID))") { await load() }
    }

    /// Its card in Recently played: "Album • Marsh", "Playlist • its owner".
    private func card(_ page: CollectionPage) -> ShelfItem {
        let kind = page.subtitle.split(separator: " • ").first.map(String.init) ?? ""
        let subtitle = ([kind] + page.artists.map(\.name)).filter { !$0.isEmpty }.joined(separator: " • ")
        guard page.isAlbum else {
            return .playlist(PlaylistCard(browseID: browseID, title: page.title, subtitle: subtitle,
                                          thumbnails: page.thumbnails))
        }
        return .album(AlbumCard(browseID: browseID, title: page.title, subtitle: subtitle, artists: page.artists,
                                thumbnails: page.thumbnails, isExplicit: false))
    }

    private func load() async {
        do {
            let first = try await ytm.collection(browseID)
            page = first
            error = nil   // a load that failed before, now fine
            tracks = first.tracks
            var token = first.continuation
            // ponytail: up to 50 more pages (~5,000 songs), one after another; load on scroll if
            // bigger playlists show up.
            for _ in 0..<50 {
                guard let next = token else { break }
                let more = try await ytm.collection(continuation: next)
                tracks += more.tracks
                token = more.continuation
            }
        } catch is CancellationError {
        } catch where page == nil {
            self.error = error.localizedDescription
        } catch {}   // the first songs show; the rest stay unloaded
    }

    /// Its row in Downloads; the songs are filled in as it downloads.
    private func downloadItem(_ page: CollectionPage) -> DownloadItem {
        DownloadItem(id: browseID, kind: page.isAlbum ? .album : .playlist, title: page.title,
                     subtitle: page.artists.map(\.name).joined(separator: ", "),
                     artworkURL: page.thumbnails.url(atLeast: 400), videoIDs: [])
    }

    /// YouTube Music's "Album • 2018" as the design writes it: "Album · 2018".
    private func dotted(_ s: String) -> String {
        s.replacingOccurrences(of: " • ", with: " · ")
    }
}
