#if DEBUG
import AppKit
import SwiftUI

/// What the dev harness's `ui` tool does by hand: clicks and typing sent straight to the window, so the pointer and the
/// keyboard stay the person's.
@MainActor enum DevHands {
    private static var clicks = 0

    static func click(_ point: [Double], with keys: [String], in window: NSWindow) {
        let place = NSPoint(x: point[0], y: window.frame.height - point[1])
        let flags = NSEvent.ModifierFlags((keys.contains("command") ? [.command] : [])
            + (keys.contains("shift") ? [.shift] : []))
        hold(flags)
        clicks += 1   // SwiftUI takes two of one number for the same click
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            // In line with the app's other events, where a row that can be dragged waits for the button to come up.
            NSEvent.mouseEvent(with: kind, location: place, modifierFlags: flags,
                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                               context: nil, eventNumber: clicks, clickCount: 1, pressure: 1)
                .map { NSApp.postEvent($0, atStart: false) }
        }
    }

    /// A row asks which keys are down (`NSEvent.modifierFlags`), not the click: they're these, until its turn is over.
    private static func hold(_ flags: NSEvent.ModifierFlags) {
        guard !flags.isEmpty,
              let asks = class_getClassMethod(NSEvent.self, NSSelectorFromString("modifierFlags")) else { return }
        let held: @convention(block) (AnyObject) -> UInt = { _ in flags.rawValue }
        let was = method_setImplementation(asks, imp_implementationWithBlock(held))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { method_setImplementation(asks, was) }
    }

    /// In the search field: the suggestions open under it.
    static func type(_ text: String, in window: NSWindow) {
        func field(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.accessibilityLabel() == "Search" { return field }
            return view.subviews.lazy.compactMap(field(in:)).first
        }
        guard let field = window.contentView.flatMap(field(in:)) else { return }
        window.makeFirstResponder(field)
        let end = NSRange(location: NSNotFound, length: 0)
        (field.currentEditor() as? NSTextView)?.insertText(text, replacementRange: end)
    }

    /// The menu bar item of a background app (`E2E`) opens nothing, so its panel is in a window of its own, on macOS's
    /// glass.
    static func showMenuBarPanel(_ player: Player, _ account: Account) {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                            defer: false)
        let content = MenuBarPlayer().environment(player).environment(account)
            .environment(SleepTimer(player: player)).environment(UpdateChecker())
            .tint(AccentChoice.red.tint)
        (panel.title, panel.isOpaque, panel.backgroundColor) = ("Menu Bar", false, .clear)
        if #available(macOS 26, *) {
            let glass = content.glassEffect(.regular, in: .rect(cornerRadius: 18))
            panel.contentView = NSHostingView(rootView: glass)
        } else {
            let frosted = content.background(.regularMaterial, in: .rect(cornerRadius: 10))
            panel.contentView = NSHostingView(rootView: frosted)
        }
        panel.isReleasedWhenClosed = false
        panel.level = .normal
        panel.orderFrontRegardless()
    }
}
#endif
