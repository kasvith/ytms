import SwiftUI
import YTMKit

/// Now Playing's cover artwork that flips 180° in place to reveal Track copyright/credits,
/// Album details, and Artist details in a card respecting the system Light/Dark appearance.
struct FlippableArtwork: View {
    let art: URL?
    let cover: Namespace.ID
    let size: CGSize
    let extras: SongExtras
    let picture: VideoPicture
    let systemColorScheme: ColorScheme
    @Environment(Player.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var flipped = false
    @State private var hovering = false

    var body: some View {
        ZStack {
            front
                .opacity(flipped ? 0 : 1)
                .allowsHitTesting(!flipped)
                .accessibilityHidden(flipped)
            ArtworkInfoSheet(extras: extras, systemColorScheme: systemColorScheme, isPresented: flipped) {
                flipped = false
            }
            .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            .opacity(flipped ? 1 : 0)
            .allowsHitTesting(flipped)
            .accessibilityHidden(!flipped)
        }
        .rotation3DEffect(.degrees(reduceMotion ? 0 : (flipped ? 180 : 0)),
                          axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        // Before the frame, so the cover takes the size it's flying through.
        .matchedGeometryEffect(id: "cover", in: cover, properties: reduceMotion ? [] : .frame)
        .frame(width: size.width, height: size.height)
        .shadow(color: .black.opacity(0.5), radius: 30, y: 24)
        .scaleEffect(reduceMotion || player.isPlaying || flipped || isWatching ? 1 : 0.94)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.22), value: flipped)
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.3), value: player.isPlaying)
        .onHover { hovering = $0 }
        .onChange(of: player.current?.albumID) { _, _ in flipped = false }
    }

    private var isWatching: Bool { picture.state == .showing }

    private var front: some View {
        Color.clear   // bounds the filled picture, whatever size it flies through
            .overlay { ArtworkView(url: art, fallback: player.current?.artworkURL) }
            .overlay { if !flipped { VideoScreen(picture: picture) } }   // a video doesn't turn over: the cover does
            .clipShape(.rect(cornerRadius: 12))
            .contentShape(.rect(cornerRadius: 12))
            .songDrag { player.current.map { [Track($0)] } ?? [] }   // onto a playlist
            .onTapGesture(count: isWatching ? 2 : 1) {
                if isWatching { MainWindow.toggleFullScreen() } else if player.current != nil { flipped = true }
            }
            .overlay(alignment: .topTrailing) {
                if player.current != nil {
                    HStack(spacing: 8) {
                        Button("Track Info", systemImage: "info") { flipped = true }
                            .help("Show track, album, and artist details")
                        if isWatching {
                            Button("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right",
                                   action: MainWindow.toggleFullScreen)
                                .help("Full Screen")
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(GlyphButtonStyle(size: 32, onGlass: true))
                    .padding(10)
                    .opacity(hovering || voiceOver || switchControl ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovering)
                }
            }
            .overlay(alignment: .bottom) { VideoFailure(picture: picture).padding(12) }
    }
}
