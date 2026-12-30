import SwiftUI
import WidgetShared

/// Audio | Video where there's a video, the cover or the picture (16:9), then title and artist with Like and More, the
/// seek bar, the transport and the volume.
struct PlayerColumn: View {
    let art: URL?
    let cover: Namespace.ID
    let layout: NowPlayingLayout
    let extras: SongExtras
    let picture: VideoPicture
    let systemColorScheme: ColorScheme

    var body: some View {
        let scale = layout.controlScale
        VStack(spacing: layout.stackSpacing) {
            if layout.switchHeight > 0 { VideoSwitch(picture: picture).fadesWhenIdle() }
            FlippableArtwork(art: art, cover: cover, size: layout.coverSize, extras: extras, picture: picture,
                             systemColorScheme: systemColorScheme)
            NowPlayingSong(scale: scale)
                .padding(.top, layout.titleTopPadding)
                .frame(width: layout.controlsWidth)
            NowPlayingTime(scale: scale)
                .frame(width: layout.controlsWidth)
                .fadesWhenIdle()
            NowPlayingTransport(spacing: layout.transportSpacing, scale: scale)
                .fadesWhenIdle()
            VolumeSlider()
                .tint(.white)
                .frame(width: layout.volumeWidth)
                .fadesWhenIdle()
        }
    }
}

/// The song: its title and who it's by, with Save, Like and More.
struct NowPlayingSong: View {
    var scale: CGFloat = 1
    @Environment(Player.self) private var player

    var body: some View {
        let actionSize = (36 * scale).rounded()
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                PlayerTitle(title: player.current?.title ?? "Nothing playing")
                    .font(.system(size: (22 * scale).rounded(), weight: .bold))
                // Their pages, as in the design: Now Playing steps aside for them.
                NowPlayingByline(showsError: false)
                    .font(.system(size: (15 * scale).rounded()))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            SaveToPlaylistButton(song: player.current, answersShortcut: true)
                .buttonStyle(GlyphButtonStyle(size: actionSize, onGlass: true))
            DislikeButton(song: player.current)
                .buttonStyle(GlyphButtonStyle(size: actionSize, onGlass: true))
            LikeButton(videoID: player.current?.videoID)
                .buttonStyle(GlyphButtonStyle(size: actionSize, onGlass: true))
            NowPlayingMoreMenu(item: player.current, size: actionSize)
        }
    }
}

/// Where the song is: the seek bar, with the time gone and left under it, or LIVE.
struct NowPlayingTime: View {
    var scale: CGFloat = 1
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 3) {
            SeekBar(thickness: (6 * scale).rounded(), height: (14 * scale).rounded())
            HStack {
                if player.isLive {
                    LiveTag(large: true)
                } else {
                    Text(timeText(player.position))
                }
                Spacer()
                if !player.isLive {
                    Text("−\(timeText(max(0, player.duration - player.position)))")
                }
            }
            .font(.system(size: (12 * scale).rounded()).monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}
