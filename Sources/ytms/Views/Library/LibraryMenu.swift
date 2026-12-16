import SwiftUI
import YTMKit

struct LibraryMenu: View {
    let item: ShelfItem
    @Environment(Account.self) private var account

    var body: some View {
        switch item {
        case .artist(let artist):
            ArtistMenu(id: artist.browseID)
        case .album(let album):
            AlbumMenu(id: album.browseID)
        case .playlist(let playlist):
            PlaylistMenu(playlist: playlist)
        case .track(let track):
            if account.isSignedIn {
                if account.library.savedIDs.contains(item.id) {
                    Button("Remove from Library", systemImage: "bookmark.slash") {
                        Task { await account.removeSaved(track.videoID, section: .songs) }
                    }
                } else {
                    Button("Add to Library", systemImage: "bookmark") {
                        Task { await account.addSavedSong(track) }
                    }
                }
            }
        default: EmptyView()
        }
    }
}

struct ArtistMenu: View {
    let id: String
    @Environment(Account.self) private var account

    var body: some View {
        if !DownloadID.isLocal(id) {
            if account.isSignedIn, account.library.sections[.subscriptions] != nil {
                let subscribed = account.library.subscribedIDs.contains(id)
                Button(subscribed ? "Unsubscribe" : "Subscribe", systemImage: subscribed ? "person.badge.minus"
                       : "person.badge.plus") {
                    Task { await account.setSubscription(!subscribed, browseID: id) }
                }
            }
            if let link = URL(string: "https://music.youtube.com/channel/\(id)") {
                PlaylistLinkItems(link: link)
            }
        }
    }
}

struct AlbumMenu: View {
    let id: String
    @Environment(Account.self) private var account

    var body: some View {
        if !DownloadID.isLocal(id), !id.hasPrefix("local-album:") {
            if account.isSignedIn {
                if account.library.savedIDs.contains("a" + id) {
                    Button("Remove from Library", systemImage: "bookmark.slash") {
                        Task { await account.removeSaved(id, section: .albums) }
                    }
                } else {
                    Button("Add to Library", systemImage: "bookmark") {
                        Task { await account.addSavedAlbum(id) }
                    }
                }
            }
            if let link = URL(string: "https://music.youtube.com/browse/\(id)") {
                PlaylistLinkItems(link: link)
            }
        }
    }
}

struct PlaylistMenu: View {
    let playlist: PlaylistCard
    @Environment(Account.self) private var account

    var body: some View {
        if account.isSignedIn, !playlist.browseID.hasPrefix("MPSP"), playlist.browseID != "VLLM" {
            if let saved = account.playlists.first(where: { $0.browseID == playlist.browseID }) {
                if !saved.isEditable {
                    Button("Remove from Library", systemImage: "bookmark.slash") {
                        Task { await account.removeSavedPlaylist(playlist.browseID) }
                    }
                }
            } else if !playlist.isEditable {
                Button("Add to Library", systemImage: "bookmark") {
                    Task { await account.addSavedPlaylist(playlist.browseID) }
                }
            }
        }
        if let link = playlist.link {
            PlaylistLinkItems(link: link)
        }
    }
}

struct SubscribedBadge: View {
    let id: String
    @Environment(Account.self) private var account

    var body: some View {
        if account.library.subscribedIDs.contains(id) {
            Image(systemName: "person.fill.checkmark")
                .foregroundStyle(.secondary)
                .help("Subscribed")
                .accessibilityLabel("Subscribed")
        }
    }
}
