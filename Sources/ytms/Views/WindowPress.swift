import AppKit

/// Whether the press just let go of moved its window. A press in the title bar, where the toolbar sits, drags
/// the window, and the pointer, having moved with it, is let go over the same button it went down on, which
/// takes it for a click. Buttons there check this before acting (the song display, opening Now Playing).
@MainActor
enum WindowPress {
    private(set) static var movedWindow = false
    private static var origin: NSPoint?
    private static var monitor: Any?

    static func watch() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
            MainActor.assumeIsolated { note(event) }
            return event
        }
    }

    private static func note(_ event: NSEvent) {
        let now = event.window?.frame.origin
        if event.type == .leftMouseDown {
            origin = now
            movedWindow = false
        } else {
            movedWindow = origin != nil && now != origin
        }
    }
}
