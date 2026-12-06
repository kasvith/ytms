import AppKit
import SwiftUI

/// Hides the window's close, minimise and zoom buttons, which a hidden title bar leaves over the
/// content (here, over the mini player's cover). ⌘W still closes the window.
struct HiddenWindowButtons: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Hider() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Hider: NSView {
        override func viewDidMoveToWindow() {
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window?.standardWindowButton(button)?.isHidden = true
            }
        }
    }
}
