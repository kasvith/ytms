import AppKit
import SwiftUI

/// The mini player: a small window that floats over other apps (Window › Mini Player, ⌥⌘M). The
/// cover with the controls over it, or a compact strip; right-click it, or the Window menu, to switch.
struct MiniPlayerView: View {
    @AppStorage("miniPlayerArtwork") private var showsArtwork = true
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// A hidden title bar still adds its height above the content (32 pt on macOS 26). Leaving it out
    /// of the content's height makes the window the form's size, the form running up under the bar.
    private static let titleBar = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height

    var body: some View {
        let size = showsArtwork ? CGSize(width: 260, height: 260) : CGSize(width: 380, height: 56)
        Color.clear
            .frame(width: size.width, height: size.height - Self.titleBar)
            .background {
                Group {
                    if showsArtwork { MiniPlayerArtwork() } else { MiniPlayerStrip() }
                }
                .ignoresSafeArea()
            }
            .windowResizeAnchor(.topTrailing)   // it opens top right: switching forms keeps it on screen
            .background(HiddenWindowButtons())
            .contextMenu {
                Toggle("Show Artwork", isOn: $showsArtwork)
            }
            .containerBackground(glass ? AnyShapeStyle(.thinMaterial) : AnyShapeStyle(.windowBackground), for: .window)
    }

    private var glass: Bool { liquidGlass && !reduceTransparency }
}
