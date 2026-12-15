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
        case .track(let track):
            if account.isSignedIn, account.library.savedIDs.contains(item.id) {
                Button("Remove from Library", systemImage: "bookmark.slash") {
                    Task { await account.removeSaved(track.videoID, section: .songs) }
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
            if account.isSignedIn, account.library.savedIDs.contains("a" + id) {
                Button("Remove from Library", systemImage: "bookmark.slash") {
                    Task { await account.removeSaved(id, section: .albums) }
                }
            }
            if let link = URL(string: "https://music.youtube.com/browse/\(id)") {
                PlaylistLinkItems(link: link)
            }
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
