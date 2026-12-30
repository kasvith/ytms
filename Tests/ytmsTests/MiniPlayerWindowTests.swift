import AppKit
import Testing
@testable import ytms

@MainActor struct MiniPlayerWindowTests {
    private final class Owner: NSObject, NSWindowDelegate {}

    /// A video's window: 16:9 whichever edge is dragged, and bigger than a cover may be.
    @Test func aVideoKeepsItsShape() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 203), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let hook = MiniPlayerWindowStyle.Hook()
        hook.style = MiniPlayerWindowStyle(keepsOnTop: false, onAllSpaces: false, form: .cover, isWide: true,
                                           reduceMotion: true, onFormChange: { _ in Issue.record("another form") })
        window.contentView?.addSubview(hook)
        hook.willStartLiveResize(window: window)
        #expect(hook.willResize(window: window, to: NSSize(width: 400, height: 203)) == NSSize(width: 400, height: 225))
        // No wider than 410: that's all CI's small screen allows it.
        #expect(hook.willResize(window: window, to: NSSize(width: 400, height: 216)) == NSSize(width: 384, height: 216))
        hook.removeFromSuperview()
    }

    @Test func closingGivesTheWindowItsDelegateBack() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 280, height: 280), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let owner = Owner()
        window.delegate = owner
        for _ in 0..<2 {   // opened, closed, opened again
            let hook = MiniPlayerWindowStyle.Hook()
            window.contentView?.addSubview(hook)
            #expect(window.delegate !== owner)
            hook.removeFromSuperview()
            #expect(window.delegate === owner)
        }
    }
}
