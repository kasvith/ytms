import AppKit
import SwiftUI

/// The main window, from the menu bar item, the Dock or ⌘0: brought back if it's there, opened if not.
/// `openWindow` alone would open a second one beside it. It takes the mini player's place: the two
/// are never on screen together.
@MainActor
enum MainWindow {
    /// The app's name, which the Window menu and an empty player show: ytms, or ytms-dev in a debug build.
    static let title = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "ytms"

    static func show(_ openWindow: OpenWindowAction) {
        DockPresence.comeBack()
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        for window in NSApp.windows where window.identifier?.rawValue.hasPrefix(MiniPlayer.id) == true {
            window.close()
        }
        NSApp.activate()
    }

    static func toggleFullScreen() {
        NSApp.windows.first { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }?.toggleFullScreen(nil)
    }
}
