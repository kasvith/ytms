import SwiftUI

/// Style B, as in the design: a floating bar along the bottom of the content. The song (with its
/// like) on the left, the transport over the progress line in the middle, Lyrics, Up Next, AirPlay
/// and the volume on the right. In a narrow window it has the toolbar's fewer controls, for the song to keep its name.
struct PlayerBar: View {
    @Binding var showsUpNext: Bool
    let cover: Namespace.ID
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @AppStorage(DislikeButton.key) private var showsDislike = false
    @State private var barWidth: CGFloat = 1000   // until it is measured

    /// Scales the center progress strip proportionally with the bar's width, from 280 pt up to 800 pt.
    nonisolated static func timelineMaxWidth(for barWidth: CGFloat) -> CGFloat {
        min(800, max(280, (barWidth * 0.42).rounded()))
    }

    /// Narrower than this, all the controls leave the song's title a word at most.
    private static let compactThreshold: CGFloat = 830

    var body: some View {
        let compact = barWidth < Self.compactThreshold
        HStack(spacing: 16) {
            HStack(spacing: 12) {
                Button(action: openNowPlaying) {
                    FlyingCover(cover: cover, cornerRadius: 9)
                }
                .frame(width: 50, height: 50)
                .buttonStyle(.plain)
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 2) {
                    PlayerTitle(title: player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                    NowPlayingByline()
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                HStack(spacing: showsDislike ? 4 : 12) {   // three stand closer, for the title
                    SaveToPlaylistButton(song: player.current, arrowEdge: .top,
                                         answersShortcut: showsNowPlaying?.wrappedValue != true)
                    DislikeButton(song: player.current)
                    LikeButton(videoID: player.current?.videoID)
                }
                .buttonStyle(GlyphButtonStyle(size: showsDislike ? 28 : 32))
            }
            .modifier(PlayingSongMenu())
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 2) {
                HStack(spacing: 8) { TransportButtons(prominentPlay: true, compact: compact) }
                PlaybackTimeline(thickness: 4)
            }
            .frame(minWidth: compact ? 200 : 280, maxWidth: compact ? 200 : Self.timelineMaxWidth(for: barWidth))

            if compact {
                HStack(spacing: 2) { PlayerExtras(showsUpNext: $showsUpNext, compact: true) }
            } else {
                extras.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .buttonStyle(GlyphButtonStyle())
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(.horizontal, 14)
        .frame(height: 76)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .modifier(PlayerSurface(cornerRadius: 28))
        .padding(12)
    }

    /// The slider while there's room for it; else the speaker and its popover.
    private var extras: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 2) {
                LyricsButton()
                UpNextToggle(showsUpNext: $showsUpNext)
                MiniPlayerButton()
                AirPlayButton()
                InlineVolume().padding(.horizontal, 4)
            }
            HStack(spacing: 2) { PlayerExtras(showsUpNext: $showsUpNext) }
        }
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
