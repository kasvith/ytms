import AppKit
import SwiftUI
import YTMKit

/// A song's menu, on right-click and behind "…", in the design's order: queue it, start its radio,
/// like it, go to its artist or album, copy or share its link.
struct SongMenu: View {
    let track: Track
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(\.page) private var page

    var body: some View {
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward", action: playNext)
        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward", action: addToQueue)
        Button("Start Radio", systemImage: "dot.radiowaves.left.and.right", action: startRadio)
        if account.isSignedIn {
            Divider()
            let liked = account.likedIDs.contains(track.videoID)
            Button(liked ? "Remove from Liked Songs" : "Like",
                   systemImage: liked ? "hand.thumbsup.slash" : "hand.thumbsup", action: toggleLike)
        }
        Divider()
        if artistID != nil {
            Button("Go to Artist", systemImage: "music.microphone", action: goToArtist)
        }
        if track.album?.browseID != nil {
            Button("Go to Album", systemImage: "square.stack", action: goToAlbum)
        }
        Divider()
        Button("Copy Link", systemImage: "link", action: copyLink)
        ShareLink(item: link)
    }

    private var link: URL { URL(string: "https://music.youtube.com/watch?v=\(track.videoID)")! }
    private var artistID: String? { track.artists.lazy.compactMap(\.browseID).first }

    private func playNext() { player.playNext([QueueItem(track)]) }
    private func addToQueue() { player.addToQueue([QueueItem(track)]) }
    private func startRadio() { Task { await player.playRadio(from: QueueItem(track)) } }

    private func toggleLike() {
        let liked = account.likedIDs.contains(track.videoID)
        Task { await account.setLiked(!liked, videoID: track.videoID) }
    }

    private func goToArtist() {
        if let artistID { page?.wrappedValue = .artist(artistID) }
    }

    private func goToAlbum() {
        if let album = track.album?.browseID { page?.wrappedValue = .collection(album) }
    }

    private func copyLink() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link.absoluteString, forType: .string)
    }
}
