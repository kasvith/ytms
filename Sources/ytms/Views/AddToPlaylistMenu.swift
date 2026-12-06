import SwiftUI
import YTMKit

/// The song menu's Add to Playlist: New Playlist…, then the account's own playlists. Saved ones and
/// mixes aren't listed: songs can't be added to them.
struct AddToPlaylistMenu: View {
    let track: Track
    @Environment(Account.self) private var account

    var body: some View {
        Menu("Add to Playlist", systemImage: "text.badge.plus") {
            Button("New Playlist…", systemImage: "plus", action: newPlaylist)
            let own = account.playlists.filter(\.isEditable)
            if !own.isEmpty {
                Divider()
                ForEach(own, id: \.browseID) { playlist in
                    Button(playlist.title) { add(to: playlist) }
                }
            }
        }
    }

    private func newPlaylist() { account.newPlaylistSong = track }

    private func add(to playlist: PlaylistCard) {
        Task { await account.add(track, to: playlist) }
    }
}
