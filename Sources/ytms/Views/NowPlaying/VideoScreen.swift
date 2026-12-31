import AVFoundation
import SwiftUI

/// The video, over the cover: nothing until there's a picture, so the cover stays until then.
struct VideoScreen: View {
    let picture: VideoPicture
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VideoLayer(player: picture.player)
            .opacity(picture.state == .showing ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: picture.state)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                picture.pixels = CGSize(width: size.width * displayScale, height: size.height * displayScale)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// An AVPlayerLayer: no controls of its own, as AVKit's view has.
private struct VideoLayer: NSViewRepresentable {
    let player: AVPlayer?

    func makeNSView(context: Context) -> Screen { Screen() }
    func updateNSView(_ screen: Screen, context: Context) { screen.show(player) }
    static func dismantleNSView(_ screen: Screen, coordinator: ()) { screen.show(nil) }

    final class Screen: NSView {
        private let picture = AVPlayerLayer()
        private var ready: NSKeyValueObservation?

        override init(frame: NSRect) {
            super.init(frame: frame)
            layer = picture
            wantsLayer = true
            // Black beside a picture of another shape, once there is one: until then the cover is seen through it.
            ready = picture.observe(\.isReadyForDisplay) { layer, _ in
                layer.backgroundColor = layer.isReadyForDisplay ? CGColor(gray: 0, alpha: 1) : nil
            }
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }

        func show(_ player: AVPlayer?) {
            if picture.player !== player { picture.player = player }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // clicks are the cover's
    }
}

/// On the cover, when the video won't load. The sound plays on.
struct VideoFailure: View {
    let picture: VideoPicture

    var body: some View {
        if picture.state == .failed {
            HStack(spacing: 4) {
                Text("Couldn’t load the video")
                Button("Try Again", action: picture.tryAgain)
                    .fontWeight(.semibold)
                    .buttonStyle(GlyphButtonStyle(size: 26, width: 78))
            }
            .font(.system(size: 12.5))
            .lineLimit(1)
            .padding(.leading, 14)
            .padding(.trailing, 5)
            .frame(height: 36)
            .modifier(PlayerSurface(cornerRadius: 18))
            .transition(.opacity)
        }
    }
}

extension View {
    /// Keeps `picture` on what plays for as long as this can be seen.
    func shows(_ picture: VideoPicture) -> some View { modifier(ShowsVideo(picture: picture)) }
}

private struct ShowsVideo: ViewModifier {
    let picture: VideoPicture
    @Environment(Player.self) private var player
    @AppStorage(VideoPicture.key) private var isWanted = false
    @AppStorage(VideoPicture.qualityKey) private var quality = 0
    @State private var isSeen = false

    func body(content: Content) -> some View {
        content
            .background { WindowVisibility(visible: $isSeen) }
            .task(id: picture.need(player, isSeen: isSeen, isWanted: isWanted)) {
                await picture.run(with: player, isSeen: isSeen, isWanted: isWanted)
            }
            .onChange(of: quality, initial: true) { picture.quality = quality }
            .environment(\.videoPicture, picture)
            .focusedSceneValue(\.videoPicture, picture)
    }
}
