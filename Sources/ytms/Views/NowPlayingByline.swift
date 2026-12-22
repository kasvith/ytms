import SwiftUI
import YTMKit

/// The line under the playing song's title, as YouTube Music has it: "Artist, Artist • Album", each name opening its
/// page (Now Playing stepping aside for it). A name YouTube Music doesn't link is plain text; a music video has no
/// album, so only its artists show. The player's error, when there is one, takes the line's place in the player bar
/// and the sidebar's card; Now Playing keeps the names.
struct NowPlayingByline: View {
    var showsError = true
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        if showsError, let error = player.lastError {
            Text(error)
        } else if let song = player.current {
            HStack(spacing: 0) {
                ForEach(Array(song.bylineArtists.enumerated()), id: \.offset) { n, artist in
                    if n > 0 { Text(", ") }
                    if let id = artist.browseID {
                        Button(artist.name) { open(.artist(id)) }
                            .buttonStyle(RowLinkStyle())
                            .accessibilityHint("Shows the artist")
                            .contextMenu { if let item = artist.artistItem { LibraryMenu(item: item) } }
                    } else {
                        Text(artist.name)
                    }
                }
                if let album = song.album, !album.isEmpty {
                    if !song.bylineArtists.isEmpty { Text(" • ") }
                    if let id = song.albumID {
                        Button(album) { open(.collection(id)) }
                            .buttonStyle(RowLinkStyle())
                            .accessibilityHint("Shows the album")
                            .contextMenu { if let item = song.albumItem { LibraryMenu(item: item) } }
                            // The artists keep their room first; a long album name gives way.
                            .layoutPriority(-1)
                    } else {
                        Text(album).layoutPriority(-1)
                    }
                }
            }
        } else {
            Text("")
        }
    }

    /// The whole line, as its tooltip: "Artist, Artist • Album".
    static func line(_ song: QueueItem) -> String {
        let artists = song.bylineArtists.map(\.name).joined(separator: ", ")
        return [artists, song.album ?? ""].filter { !$0.isEmpty }.joined(separator: " • ")
    }

    private func open(_ destination: SidebarItem) {
        showsNowPlaying?.wrappedValue = false
        page?.wrappedValue = destination
    }
}
