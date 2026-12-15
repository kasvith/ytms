import SwiftUI
import YTMKit

/// Compact song rows share the table's artist and album menus.
struct TrackByline: View {
    let track: Track

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(track.artists.enumerated()), id: \.offset) { index, artist in
                if index > 0 { Text(", ") }
                if let id = artist.browseID {
                    Text(artist.name).contextMenu { ArtistMenu(id: id) }
                    SubscribedBadge(id: id)
                } else {
                    Text(artist.name)
                }
            }
            if let album = track.album {
                if !track.artists.isEmpty { Text(" · ") }
                Text(album.name)
                    .contextMenu { if let id = album.browseID { AlbumMenu(id: id) } }
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}
