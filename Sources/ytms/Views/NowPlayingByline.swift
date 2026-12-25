import SwiftUI
import YTMKit

/// The line under the playing song's title, as YouTube Music has it: "Artist, Artist • Album", each name opening its
/// page. The player's error, when there is one, takes the line's place in the player bar and the sidebar's card; Now
/// Playing keeps the names.
struct NowPlayingByline: View {
    var showsError = true
    @Environment(Player.self) private var player

    var body: some View {
        if showsError, let error = player.lastError {
            Text(error).helpWhereCut(error)
        } else {
            NameLine(parts: player.current?.nameParts ?? [])
        }
    }
}

extension QueueItem {
    /// "Artist, Artist • Album"; a music video has no album.
    var nameParts: [NamePart] {
        let artists = bylineArtists.nameParts
        guard let album, !album.isEmpty else { return artists }
        return artists + (artists.isEmpty ? [] : [NamePart(text: " • ")]) + [NamePart(text: album, item: albumItem)]
    }
}
