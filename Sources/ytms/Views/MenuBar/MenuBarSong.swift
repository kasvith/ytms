import SwiftUI

/// The menu bar panel's song: its cover, title and artist, and Save to Playlist, Dislike and Like when signed in.
struct MenuBarSong: View {
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @AppStorage(DislikeButton.key) private var showsDislike = false

    var body: some View {
        let song = player.current
        HStack(spacing: 12) {
            ArtworkView(url: song?.artworkURL?.artwork(size: 112), fallback: song?.artworkURL)
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(song?.title ?? "Nothing playing")
                    .font(.system(size: 14, weight: .semibold))
                HStack(spacing: 5) {
                    if player.isLive { LiveDot() }
                    Text(song?.artist ?? "Play something in ytms")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if account.isSignedIn, let song {
                HStack(spacing: showsDislike ? 4 : 12) {   // three stand closer, for the title
                    SaveToPlaylistButton(song: song)
                    DislikeButton(song: song)
                    LikeButton(videoID: song.videoID)
                }
                .buttonStyle(GlyphButtonStyle(size: 30))
            }
        }
    }
}
