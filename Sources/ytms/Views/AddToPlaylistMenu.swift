import SwiftUI
import YTMKit

/// The song menu's Add to Playlist: the account's own playlists, those used last first (Recent), then
/// New Playlist…. Saved ones and mixes aren't listed: songs can't be added to them. An add goes the way
/// Save to Playlist's do, so it shows the banner and can be undone.
struct AddToPlaylistMenu: View {
    let track: Track
    @Environment(Account.self) private var account

    var body: some View {
        let (recent, rest) = account.saver.recents.split(account.playlists.filter(\.isEditable))
        Menu("Add to Playlist", systemImage: "text.badge.plus") {
            if !recent.isEmpty {
                Section("Recent") { ForEach(recent, id: \.browseID, content: item) }
            }
            if !rest.isEmpty {
                Section { ForEach(rest, id: \.browseID, content: item) }
            }
            Section {
                Button("New Playlist…", systemImage: "plus", action: newPlaylist)
            }
        }
    }

    private func item(_ playlist: PlaylistCard) -> some View {
        Button(playlist.title) { add(to: playlist) }
    }

    private func newPlaylist() { account.newPlaylistSong = track }

    private func add(to playlist: PlaylistCard) {
        let saver = account.saver, song = QueueItem(track)
        Task { await saver.add(song, to: playlist) }
    }
}
