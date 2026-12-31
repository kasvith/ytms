import AppKit
import Testing
@testable import ytms

@MainActor struct DockPresenceTests {
    /// Out of the Dock only with the setting on, a menu bar icon to come back by and no window open.
    @Test func leavesTheDockWithoutAWindow() {
        #expect(DockPresence.isUnwanted(isOn: true, hasMenuBarIcon: true, hasWindow: false))
        #expect(!DockPresence.isUnwanted(isOn: true, hasMenuBarIcon: true, hasWindow: true))
        #expect(!DockPresence.isUnwanted(isOn: true, hasMenuBarIcon: false, hasWindow: false))
        #expect(!DockPresence.isUnwanted(isOn: false, hasMenuBarIcon: true, hasWindow: false))
        // Hidden with ⌘H, its windows read as closed: it stays.
        #expect(!DockPresence.isUnwanted(isOn: true, hasMenuBarIcon: true, hasWindow: nil))
    }

    /// The menu bar item's panel and other floating bits aren't windows to stay in the Dock for.
    @Test func whatCountsAsAWindow() {
        let away = NSRect(x: -4000, y: -4000, width: 200, height: 200)
        let window = NSWindow(contentRect: away, styleMask: [.titled, .closable], backing: .buffered, defer: true)
        let panel = NSPanel(contentRect: away, styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        panel.isReleasedWhenClosed = false
        #expect(!DockPresence.isOpen(window))
        window.orderBack(nil)
        panel.orderBack(nil)
        #expect(DockPresence.isOpen(window))
        #expect(!DockPresence.isOpen(panel))
        window.close()
        panel.close()
        #expect(!DockPresence.isOpen(window))
    }
}
