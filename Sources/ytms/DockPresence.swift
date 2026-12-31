import AppKit

/// Settings › General › Hide from the Dock when its windows are closed: ytms then plays on from the menu bar alone, out
/// of ⌘Tab too, as macOS ties the two together. Any window that opens brings it back, and so does turning its menu bar
/// icon off: there's always a way in.
@MainActor
enum DockPresence {
    static let key = "hidesFromDock"
    private(set) static var isHidden = false
    private static var isWatching = false
    private static var hiding: Task<Void, Never>?

    /// From the first window on: until there is one, ytms is only opening. Safe to repeat.
    static func watch() {
        guard !isWatching else { return }
        isWatching = true
        let changes = [NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification,
                       NSWindow.willCloseNotification, NSApplication.didUnhideNotification,
                       UserDefaults.didChangeNotification]
        for change in changes {
            NotificationCenter.default.addObserver(forName: change, object: nil, queue: .main) { _ in
                Task { @MainActor in update() }   // in a moment: a window that closes says so before it has
            }
        }
    }

    /// Back in the Dock. Before a window opens and ytms comes to the front, or its menus stay away.
    static func comeBack() {
        hiding?.cancel()
        hiding = nil
        guard isHidden else { return }
        isHidden = false
        NSApp.setActivationPolicy(.regular)
        NSApp.dockTile.display()   // a new icon, without what DockIcon drew on the last one
    }

    private static func update() {
        guard isUnwanted else { return comeBack() }
        guard !isHidden, hiding == nil, NSApp.activationPolicy() == .regular else { return }
        hiding = Task {
            // Not between two windows, as when the mini player takes the main one's place.
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            hiding = nil
            if isUnwanted { isHidden = NSApp.setActivationPolicy(.accessory) }
        }
    }

    private static var isUnwanted: Bool {
        let settings = UserDefaults.standard
        return isUnwanted(isOn: settings.bool(forKey: key),
                          hasMenuBarIcon: settings.object(forKey: "menuBarExtra") as? Bool ?? true,
                          hasWindow: NSApp.isHidden ? nil : NSApp.windows.contains(where: isOpen))
    }

    /// `hasWindow` is nil while ytms is hidden (⌘H), when every window reads as closed: it stays where it is.
    static func isUnwanted(isOn: Bool, hasMenuBarIcon: Bool, hasWindow: Bool?) -> Bool {
        isOn && hasMenuBarIcon && !(hasWindow ?? !isHidden)
    }

    /// A window of ytms's own, on screen or minimised: not a menu, a popover or the menu bar item's panel.
    static func isOpen(_ window: NSWindow) -> Bool {
        window.isMiniaturized || window.isVisible && window.canBecomeMain
    }
}
