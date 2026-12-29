import SwiftUI

/// Style C, as in the design: a card docked at the bottom of the sidebar. The song and its like,
/// the progress line between its times, the transport, then Lyrics, Up Next, AirPlay and Volume.
struct SidebarPlayerCard: View {
    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @AppStorage(DislikeButton.key) private var showsDislike = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button(action: openNowPlaying) {
                    FlyingCover(cover: cover, cornerRadius: 8)
                }
                .frame(width: 46, height: 46)
                .buttonStyle(.plain)
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 1) {
                    PlayerTitle(title: player.current?.title ?? "Nothing playing")
                        .font(.system(size: 12.5, weight: .semibold))
                    NowPlayingByline()
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Group {
                    if !showsDislike { save }
                    DislikeButton(song: player.current)
                    LikeButton(videoID: player.current?.videoID)
                }
                .buttonStyle(GlyphButtonStyle(size: 28))
            }
            .modifier(PlayingSongMenu())
            PlaybackTimeline(thickness: 3)
            HStack(spacing: 0) {
                TransportButtons(prominentPlay: true).frame(maxWidth: .infinity)
            }
            HStack(spacing: 0) {
                Group {
                    if showsDislike { save }   // the title has no room for a third button
                    PlayerExtras(showsUpNext: $showsUpNext)
                }
                .buttonStyle(GlyphButtonStyle(width: showsDislike ? 28 : nil))   // six at 32 would widen the card
                .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(GlyphButtonStyle())
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(10)
        .modifier(PlayerSurface(cornerRadius: 16))
        .padding(8)
    }

    private var save: some View {
        SaveToPlaylistButton(song: player.current, arrowEdge: .top,
                             answersShortcut: showsNowPlaying?.wrappedValue != true)
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
