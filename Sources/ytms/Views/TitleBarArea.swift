import AppKit
import SwiftUI

extension View {
    /// Empty space standing in for the title bar: a drag moves the window, and a double-click does what
    /// a title bar's does (System Settings › Desktop & Dock): zoom, minimise or nothing.
    func titleBarArea() -> some View {
        contentShape(.rect)
            .gesture(WindowDragGesture())
            .simultaneousGesture(TapGesture(count: 2).onEnded(TitleBarDoubleClick.perform))
    }
}

@MainActor
enum TitleBarDoubleClick {
    static func perform() {
        guard let window = NSApp.currentEvent?.window ?? NSApp.keyWindow else { return }
        let defaults = UserDefaults.standard
        let legacy = defaults.bool(forKey: "AppleMiniaturizeOnDoubleClick") ? "Minimize" : "Maximize"
        switch defaults.string(forKey: "AppleActionOnDoubleClick") ?? legacy {
        case "Minimize": window.miniaturize(nil)
        case "None": break
        // ponytail: "Fill" zooms too, which fills the screen here; Window › Fill has no public API.
        default: window.zoom(nil)
        }
    }
}
