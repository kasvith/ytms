import SwiftUI
import YTMKit

/// Save to Playlist, as in the design: the song, a field to find a playlist, the account's own playlists
/// (Recent first, then All Playlists) with a checkmark on those that have the song, and New Playlist….
/// The rows show at once; the checkmarks come when YouTube says which playlists hold the song.
struct SaveToPlaylistPopover: View {
    let song: QueueItem
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    /// Recent as it was when the popover opened, so a row doesn't move from under the pointer.
    @State private var recentIDs: [String]?

    var body: some View {
        let saver = account.saver
        let recents = RecentPlaylists(recentIDs ?? saver.recents.ids)
        let (recent, rest) = recents.split(account.playlists.filter(\.isEditable))
        VStack(alignment: .leading, spacing: 0) {
            header
            PlaylistFindField(text: $query)
                .padding(.horizontal, 2)
                .padding(.bottom, 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PlaylistSection(title: "Recent", playlists: recent.filter(matches), song: song)
                    PlaylistSection(title: "All Playlists", playlists: rest.filter(matches), song: song)
                    if !(recent + rest).contains(where: matches) {
                        Text(query.isEmpty ? "No playlists of your own yet" : "No playlists match")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 360)
            Divider().padding(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
            NewPlaylistFooter(song: song) { dismiss() }
        }
        .padding(8)
        .frame(width: 340)
        .onAppear { recentIDs = saver.recents.ids }
        .task { await saver.loadHoldings(of: song.videoID) }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ArtworkView(url: song.artworkURL)
                .frame(width: 40, height: 40)
                .clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 1) {
                Text(song.title).fontWeight(.semibold)
                Text(song.artist)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .padding(EdgeInsets(top: 4, leading: 6, bottom: 10, trailing: 6))
        .accessibilityElement(children: .combine)
    }

    private func matches(_ playlist: PlaylistCard) -> Bool {
        let typed = query.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty || playlist.title.localizedStandardContains(typed)
    }
}
