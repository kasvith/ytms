import SwiftUI
import YTMKit

/// One of the account's playlists in Save to Playlist: its cover, name and count, and a checkmark while
/// the song is in it. A click adds the song, or takes it out.
struct PlaylistToggleRow: View {
    let playlist: PlaylistCard
    let song: QueueItem
    @Environment(Account.self) private var account

    var body: some View {
        let saver = account.saver
        let holds = saver.holds(song.videoID, playlist)
        Button(action: toggle) {
            HStack(spacing: 9) {
                ArtworkView(url: playlist.thumbnails.url(atLeast: 56))
                    .frame(width: 28, height: 28)
                    .clipShape(.rect(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: playlist.title)
                    if let count = saver.songCount(of: playlist) {
                        Text("^[\(count) song](inflect: true)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if holds {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityAddTraits(holds ? [.isToggle, .isSelected] : .isToggle)
        .accessibilityHint(holds ? "Takes the song out of this playlist" : "Adds the song to this playlist")
    }

    private func toggle() {
        let saver = account.saver, song = self.song, playlist = self.playlist
        Task { await saver.toggle(song, in: playlist) }
    }
}
