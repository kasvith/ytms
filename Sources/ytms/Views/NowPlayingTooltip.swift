import AppKit
import SwiftUI

/// A title and the line under it, shown whole above them when either is cut short ("…") and the pointer has rested on
/// them a second. Not scrolled instead: the names are links, and one sliding from under the pointer would be clicked by
/// mistake.
///
/// Not SwiftUI's `.help`: its tooltip waits again from the start each time the window draws, which it does all the
/// time while a song plays (the progress line, the moving bars), so it never came. Nor a view laid over the text: glass
/// and the sidebar may cover it. So the wait is our own, and the tooltip a card on the player's surface in a small
/// panel of the window's (`TooltipPanel`): over everything in the window, never taking a click or the focus, and gone
/// with the pointer.
///
/// A page can have hundreds of these, so all it takes is made once the pointer is on the text (`TooltipWatch`).
private struct CutShortTooltip<Whole: View>: ViewModifier {
    let title: String
    let line: String
    let whole: () -> Whole
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background { if hovering, !title.isEmpty { TooltipWatch(title: title, line: line, whole: whole) } }
            .contentShape(.rect)
            .onHover { hovering = $0 }
    }
}

extension View {
    /// See `CutShortTooltip`: on the stack of a title and the line under it. `whole` is that stack with all its words:
    /// wider or taller than the stack when something in it is cut short.
    func cutShortTooltip(title: String, line: String, whole: @escaping () -> some View) -> some View {
        modifier(CutShortTooltip(title: title, line: line, whole: whole))
    }

    /// The same on the playing song's title and the line under it: the player's error there in place of the names.
    func nowPlayingTooltip(showsError: Bool = true) -> some View {
        modifier(NowPlayingTooltip(showsError: showsError))
    }
}

private struct NowPlayingTooltip: ViewModifier {
    let showsError: Bool
    @Environment(Player.self) private var player

    func body(content: Content) -> some View {
        let line = player.current.map(NowPlayingByline.line) ?? ""
        content.cutShortTooltip(title: player.current?.title ?? "",
                                line: showsError ? player.lastError ?? line : line) {
            content.fixedSize(horizontal: true, vertical: false)
        }
    }
}

/// Behind the text while the pointer is on it: measures whether it's cut short, waits, and shows the tooltip.
private struct TooltipWatch<Whole: View>: View {
    let title: String
    let line: String
    let whole: () -> Whole
    @State private var shownSize: CGSize?
    @State private var wholeSize: CGSize?
    /// Clicked, or scrolled away, since the pointer came: no tooltip until it comes again.
    @State private var dismissed = false
    @State private var monitor: Any?
    @State private var panel = TooltipPanel()

    var body: some View {
        Color.clear
            .onGeometryChange(for: CGSize.self) { $0.size } action: { shownSize = $0 }
            .background(TooltipAnchor(panel: panel))
            .background(alignment: .topLeading) {
                whole()
                    .hidden()
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { wholeSize = $0 }
            }
            .task(id: tooltip) {
                guard let tooltip else { return panel.hide() }
                try? await Task.sleep(for: .seconds(1))   // about macOS's own wait
                if !Task.isCancelled { panel.show(tooltip.title, tooltip.line) }
            }
            .onAppear {
                // Watched here, not with a gesture: one on the text would take the click from the card it's on.
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .scrollWheel]) {
                    dismissed = true
                    return $0
                }
            }
            .onDisappear {
                monitor.map(NSEvent.removeMonitor)
                panel.hide()
            }
    }

    /// The tooltip to show, once the pointer has stayed: nil while there's none to show.
    private var tooltip: Tooltip? {
        guard !dismissed, let wholeSize, let shownSize, TooltipPanel.isCut(whole: wholeSize, shown: shownSize) else {
            return nil
        }
        return Tooltip(title: title, line: line)
    }

    private struct Tooltip: Equatable {
        let title: String
        let line: String
    }
}

/// Where the tooltip goes: the view it's for, as AppKit sees it.
private struct TooltipAnchor: NSViewRepresentable {
    let panel: TooltipPanel

    func makeNSView(context: Context) -> NSView {
        let view = PassThrough()
        panel.anchor = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { panel.anchor = view }

    /// Takes no clicks: they're the title's and the links'.
    private final class PassThrough: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

/// The tooltip: a small card of the window's, on the player's own surface, just above the view and kept on screen. A
/// panel, so that nothing in the window clips or covers it; it takes no click and never the focus.
@MainActor final class TooltipPanel {
    weak var anchor: NSView?
    private var panel: NSPanel?
    /// Wider than this, the text wraps.
    private static let maxWidth: CGFloat = 360
    /// Room around the card in its panel for the surface's shadow, which the panel would cut off.
    static let margin: CGFloat = 12
    /// Between the card and the view.
    static let gap: CGFloat = 6

    /// Whether text that's `shown` that size is cut short, given its size with all its words. Half a point is rounding.
    static func isCut(whole: CGSize, shown: CGSize) -> Bool {
        whole.width > shown.width + 0.5 || whole.height > shown.height + 0.5
    }

    func show(_ title: String, _ line: String) {
        guard let anchor, let window = anchor.window, window.isVisible else { return }
        let host = NSHostingController(rootView: TooltipCard(title: title, line: line))
        let size = host.sizeThatFits(in: CGSize(width: Self.maxWidth + 2 * Self.margin,
                                                height: .greatestFiniteMagnitude))
        let box = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let frame = Self.frame(size, over: box, on: window.screen?.visibleFrame)
        let panel = self.panel ?? Self.makePanel()
        self.panel = panel
        panel.appearance = window.effectiveAppearance
        panel.contentViewController = host
        panel.setFrame(frame, display: true)
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        // A short fade in, as the app's other surfaces come: a fade is Reduce Motion's form too.
        panel.alphaValue = 0
        panel.orderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    /// The panel's frame for a card (with its margin) of `size`: the card just above the view, from its leading edge;
    /// kept on screen, and below the view where there's no room above.
    static func frame(_ size: CGSize, over box: NSRect, on screen: NSRect?) -> NSRect {
        var frame = NSRect(x: box.minX - margin, y: box.maxY + gap - margin,
                           width: ceil(size.width), height: ceil(size.height))
        if let screen {
            frame.origin.x = min(max(frame.minX, screen.minX - margin + 4), screen.maxX - frame.width + margin - 4)
            if frame.maxY - margin > screen.maxY { frame.origin.y = box.minY - gap - frame.height + margin }
        }
        return frame
    }

    static func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                            defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false   // the surface draws its own
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        return panel
    }
}

/// The title over the line, as the player shows them but whole: on the player's surface (DESIGN.md: our own floating
/// parts go through `PlayerSurface`).
private struct TooltipCard: View {
    let title: String
    let line: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12.5, weight: .semibold))
            if !line.isEmpty {
                Text(line).font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .modifier(PlayerSurface(cornerRadius: 12))
        .padding(TooltipPanel.margin)
    }
}
