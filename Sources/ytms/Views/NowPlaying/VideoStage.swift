import SwiftUI

/// Full screen, watching: the picture as big as the display, black beside it. The cover until it's there.
struct VideoStage: View {
    let art: URL?
    let picture: VideoPicture
    @Environment(Player.self) private var player

    var body: some View {
        let isWide = player.current?.isVideo == true
        Color.black
            .overlay {
                GeometryReader { geo in
                    ArtworkView(url: art, fallback: player.current?.artworkURL)
                        .aspectRatio(isWide ? 16 / 9 : 1, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: isWide ? 0 : 12))
                        .frame(height: isWide ? nil : geo.size.height * 0.52)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
                .opacity(picture.state == .showing ? 0 : 1)
            }
            .overlay { VideoScreen(picture: picture) }
            .overlay {   // under the controls, and gone with them
                LinearGradient(stops: [.init(color: .black.opacity(0.6), location: 0),
                                       .init(color: .clear, location: 0.2),
                                       .init(color: .clear, location: 0.52),
                                       .init(color: .black.opacity(0.86), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .fadesWhenIdle()
            }
            .contentShape(.rect)
            .onTapGesture(count: 2, perform: MainWindow.toggleFullScreen)
            .ignoresSafeArea()
    }
}

/// The song, the time and the transport along the bottom of the picture.
struct VideoControls: View {
    /// What the panel leaves free for them.
    static let height: CGFloat = 196
    let picture: VideoPicture

    var body: some View {
        VStack(spacing: 14) {
            VideoFailure(picture: picture)
            NowPlayingSong()
            NowPlayingTime()
            HStack(spacing: 0) {
                VideoSwitch(picture: picture).frame(maxWidth: .infinity, alignment: .leading)
                NowPlayingTransport(scale: 0.9)
                HStack(spacing: 16) {
                    VolumeSlider().tint(.white).frame(width: 170)
                    Button("Exit Full Screen", systemImage: "arrow.down.right.and.arrow.up.left",
                           action: MainWindow.toggleFullScreen)
                        .labelStyle(.iconOnly)
                        .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
                        .keyboardShortcut(.cancelAction)
                        .help("Exit Full Screen")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, 40)
        .padding(.bottom, 28)
        .fadesWhenIdle()
    }
}
