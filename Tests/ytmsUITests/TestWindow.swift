import AppKit
import ObjectiveC
import SwiftUI
import Testing
@testable import TestSupport
@testable import ytms

/// Every test with a window, one after another: they share the process's settings and `FakeYouTube`.
@MainActor @Suite(.serialized, Shares()) struct WindowTests {
    /// And one run after another on one Mac, whichever folder it's from: they'd share the settings and the account's files.
    /// Settings go by the process's name, which each of `scripts/window-tests.sh`'s has of its own.
    private static let turn = flock(open(NSTemporaryDirectory() + "\(ProcessInfo.processInfo.processName)-ui.lock",
                                         O_CREAT | O_RDWR, 0o600), LOCK_EX)

    init() { _ = Self.turn }
}

/// `scripts/window-tests.sh` runs these in several processes at once, which share them out as they go: the first to get to
/// a test (or to one of its arguments) puts a file for it in `YTMS_SHARES`, and the others pass it by.
private struct Shares: SuiteTrait, TestTrait, TestScoping {
    let isRecursive = true
    private static let folder = ProcessInfo.processInfo.environment["YTMS_SHARES"]
    /// How often each test has come up: its arguments do so in the same order in every process.
    @MainActor private static var turns: [String: Int] = [:]

    func provideScope(for test: Test, testCase: Test.Case?, performing body: @Sendable () async throws -> Void) async throws {
        if let folder = Self.folder, try await !Self.isFirst(to: test.name, in: folder) { return }
        try await body()
    }

    @MainActor private static func isFirst(to test: String, in folder: String) throws -> Bool {
        turns[test, default: 0] += 1
        let file = open("\(folder)/\(test) \(turns[test, default: 0])", O_CREAT | O_EXCL, 0o600)
        guard file < 0 else { return close(file) == 0 }
        guard errno == EEXIST else { throw CocoaError(.fileWriteUnknown) }   // else nobody would run it
        return false
    }
}

/// ytms's real main window, signed in to `FakeYouTube`'s account: the app's own views, player and requests. It's
/// never on screen, so it takes nothing from whoever runs the tests.
@MainActor final class TestWindow {
    let window: NSWindow
    /// The page `placePage` has seen to.
    private weak var placed: NSScrollView?
    let account: Account
    let player: Player
    private let savedSettings: [String: Any]
    private static let settings = ProcessInfo.processInfo.processName

    /// Runs `body` with a window on `library`, then puts the settings back and deletes what the app kept on disk.
    /// Without `animates`, every change is there at once: half a second less for each page opened. `tabsEverywhere` is
    /// macOS's Keyboard navigation setting, whatever it is on this Mac.
    static func with(_ library: FakeYouTube.Library, size: NSSize = NSSize(width: 1280, height: 800),
                     scrollBars: NSScroller.Style = .legacy, signedIn: Bool = true,
                     animates: Bool = false, reduceMotion: Bool = false, tabsEverywhere: Bool = false,
                     player: PlayerStyle = .toolbar,
                     _ body: (TestWindow) async throws -> Void) async throws {
        ScrollBars.use(scrollBars)
        KeyboardNavigation.use(tabsEverywhere)
        let window = try await TestWindow(library, size: size, signedIn: signedIn, animates: animates,
                                          reduceMotion: reduceMotion, style: player)
        do { try await body(window) } catch {
            window.close()
            throw error
        }
        window.close()
    }

    private init(_ library: FakeYouTube.Library, size: NSSize, signedIn: Bool, animates: Bool,
                 reduceMotion: Bool, style: PlayerStyle) async throws {
        URLProtocol.registerClass(FakeYouTube.self)
        FakeYouTube.library = library
        let defaults = UserDefaults.standard
        savedSettings = defaults.persistentDomain(forName: Self.settings) ?? [:]
        defaults.removePersistentDomain(forName: Self.settings)
        defaults.set(style.rawValue, forKey: "playerStyle")
        let saved = SavedAccount(id: "ytms-ui-tests", name: "Test Listener")
        defaults.setVolatileDomain(signedIn ? ["accounts": try JSONEncoder().encode([saved])] : [:],
                                   forName: UserDefaults.argumentDomain)
        account = Account()
        // A song is asked for, and goes on loading: nothing is ever heard.
        player = Player(resolve: { _ in
            try await Task.sleep(for: .seconds(3600))
            throw CancellationError()
        })
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .resizable],
                          backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let downloads = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        let host = NSHostingView(rootView: RootView().environment(player).environment(account)
            .environment(Downloads(indexURL: downloads, folder: URL(filePath: "/Volumes/ytms-not-connected")))
            .environment(\._accessibilityReduceMotion, reduceMotion)
            .transaction {
                if !animates { ($0.animation, $0.disablesAnimations) = (nil, true) }
            })
        host.sizingOptions = []   // the window's size is ours
        window.contentView = host
        window.setContentSize(size)
        if signedIn {   // given its cookies here, the account never goes to the Keychain
            await account.use(Identity(account: saved.id), cookies: "SAPISID=test; __Secure-3PAPISID=test")
        } else {
            await ytm.setAuth(nil)
        }
        try await settle()
    }

    /// A plain list in a window like it, with nothing of ytms in it: what a macOS lets a test at is asked of its rows.
    static func plainList(_ row: @escaping (Int) -> some View) async -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800), styleMask: [.titled, .resizable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<200, id: \.self) { row($0).frame(maxWidth: .infinity).frame(height: 46) }
            }
        })
        host.sizingOptions = []
        window.contentView = host
        window.layoutIfNeeded()
        try? await Task.sleep(for: .milliseconds(100))
        return window
    }

    private func close() {
        window.close()
        account.library.forget(account: "ytms-ui-tests")
        UserDefaults.standard.setPersistentDomain(savedSettings, forName: Self.settings)
    }

    /// Goes to a page by the dev harness's name for it ("albums", or a playlist's `VL…`), and waits for it.
    func open(_ page: String) async throws {
        try await ask(["page": page])
    }

    /// What the dev harness's `ui` tool does: `upNext`, `nowPlaying`, `query`.
    func ask(_ what: [String: Any]) async throws {
        NotificationCenter.default.post(name: .devUI, object: nil, userInfo: what)
        placed = nil
        try await settle()
    }

    func resize(_ size: NSSize) async throws {
        window.setContentSize(size)
        try await settle()
    }

    /// Lays the window out until the app has nothing left to do or to ask for. What freezes ytms on screen (a page that gains and
    /// loses its scroll bar without end, a list that keeps guessing its height) never gets there, and throws.
    /// A song that's playing is paused first: the bars beside it never stop moving.
    func settle() async throws {
        if player.isPlaying { player.togglePlay() }
        var quiet = 0, turns = 0   // not seconds: a slow Mac takes few turns in many, and gets there
        while quiet < 8, turns < 1000 {
            turns += 1
            let before = Self.cpuSeconds(), asked = FakeYouTube.asked.count
            window.layoutIfNeeded()
            try? await Task.sleep(for: .milliseconds(10))
            quiet = Self.cpuSeconds() - before < 0.002 && FakeYouTube.asked.count == asked ? quiet + 1 : 0
        }
        if quiet < 8 { throw NeverSettles(window: window.frame.size, page: page?.documentView?.frame.size ?? .zero) }
    }

    /// Settles again and again until it's so. By turns too, and out of them it's a failure where it waited.
    func settle(until done: () async throws -> Bool, at place: SourceLocation = #_sourceLocation) async throws {
        for _ in 0..<300 {
            if try await done() { return }
            try await settle()
        }
        Issue.record("what this waits for never came. \(pointerNews)", sourceLocation: place)
    }

    /// Rests the pointer on the middle of one of the page's elements or, with nil, off the window. It gets there in a few
    /// small steps, as a hand's does.
    func point(at element: Element?) async throws { try await point(on: element?.frame) }

    func point(on frame: NSRect?) async throws {
        let view = try #require(window.contentView)
        guard let frame else {
            PretendPointer.move(to: nil, in: view)
            return try await settle()
        }
        let place = Self.middle(of: frame, in: window)
        for step in (0..<4).reversed() {
            PretendPointer.move(to: NSPoint(x: place.x - Double(step), y: place.y), in: view)
            try await settle()
        }
    }

    /// The middle of an element, in the window.
    private static func middle(of element: Element, in window: NSWindow) -> NSPoint { middle(of: element.frame, in: window) }
    private static func middle(of frame: NSRect, in window: NSWindow) -> NSPoint {
        window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
    }

    /// What's drawn at a place on the screen, where the window would be.
    func picture(of frame: NSRect) throws -> Data {
        let view = try #require(window.contentView), place = view.convert(window.convertFromScreen(frame), from: nil)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: place))
        view.cacheDisplay(in: place, to: bitmap)
        return try #require(bitmap.tiffRepresentation)
    }

    /// For a test the pointer's news didn't reach: where it is, what's there, and who follows it.
    var pointerNews: String { window.contentView.map(PretendPointer.news) ?? "no view" }

    /// Presses Space, for whatever has the keyboard.
    func space() async throws {
        KeyboardNavigation.type(" ", code: 49, in: window)
        try await settle()
    }

    /// Presses Tab, and says what has the keyboard then.
    func tab() async throws -> String {
        KeyboardNavigation.take(window)
        KeyboardNavigation.type("\t", code: 48, in: window)
        _ = try await pageElements
        return Self.hasKeyboard(in: window)
    }

    /// The label of what has the keyboard: of what's where it is.
    static func hasKeyboard(in window: NSWindow) -> String {
        guard let focused = window.firstResponder as? NSView else { return "" }
        let place = focused.convert(NSPoint(x: focused.bounds.midX, y: focused.bounds.midY), to: nil)
        return elements(in: window).all.last {
            let its = middle(of: $0, in: window)
            return abs(its.x - place.x) < 2 && abs(its.y - place.y) < 2 && !$0.label.isEmpty
        }?.label ?? ""
    }

    /// SwiftUI's own keeper of a window's tooltips, asked as AppKit asks it once the pointer has rested. Not public.
    private static let tooltips = NSSelectorFromString("_dynamicToolTipManager")
    private static let tooltipAt = NSSelectorFromString("dynamicToolTipStringAtPoint:trackingRect:")
    static func tellsTooltips() async -> Bool {
        let window = await plainList { n in Text(verbatim: "Row \(n)").help(Text(verbatim: "All of row \(n)")) }
        let tooltip = try? tooltip(over: "Row 5", in: window)
        window.close()
        return isCovered(tooltip == "All of row 5", "the tooltips of what's cut short")
    }

    /// The tooltip macOS shows once the pointer has rested on the first thing that says `text`.
    func tooltip(over text: String) async throws -> String? {
        _ = try await elements
        return try Self.tooltip(over: text, in: window)
    }

    private static func tooltip(over text: String, in window: NSWindow) throws -> String? {
        let element = try #require(elements(in: window).all.first { $0.label == text || $0.value == text }, "\(text) isn't there")
        guard let view = window.contentView, view.responds(to: tooltips),
              let manager = view.perform(tooltips)?.takeUnretainedValue() as? NSObject, manager.responds(to: tooltipAt)
        else { return nil }
        let ask = unsafeBitCast(manager.method(for: tooltipAt), to: (@convention(c) (
            AnyObject, Selector, NSPoint, UnsafeMutablePointer<NSRect>?) -> AnyObject?).self)
        var area = NSRect.zero
        return ask(manager, tooltipAt, view.convert(middle(of: element, in: window), from: nil), &area) as? String
    }

    struct NeverSettles: Error { let window: NSSize, page: NSSize }

    /// How long the main thread has worked so far. Waiting, and whatever else the Mac is doing, don't count.
    static func cpuSeconds() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e9 }

    // MARK: Scrolling

    /// Everything that scrolls up and down, the widest first: the page, then Up Next and the sidebar.
    var scrollViews: [NSScrollView] {
        func all(_ view: NSView) -> [NSScrollView] {
            view.subviews.flatMap { [$0 as? NSScrollView].compactMap(\.self) + all($0) }
        }
        return (window.contentView.map(all) ?? []).filter { $0.frame.height > 200 }
            .sorted { $0.frame.width > $1.frame.width }
    }
    var page: NSScrollView? { scrollViews.first }
    var sidebar: NSScrollView? { scrollViews.last }

    /// Has SwiftUI know where the page is. In a window that's off screen, macOS 26 doesn't tell it that the page is beside
    /// the sidebar, not under it, until it scrolls: what's on it says it's that much further left, and the pointer, on one
    /// card, was on the next.
    func placePage() async throws {
        guard #unavailable(macOS 27), let page, page !== placed else { return }
        placed = page
        let clip = page.contentView, place = clip.bounds.origin
        for x in [place.x + 1, place.x] {
            clip.scroll(to: NSPoint(x: x, y: place.y))
            page.reflectScrolledClipView(clip)
            try await settle()
        }
    }

    /// Scrolls to `part` of the way down, 0 to 1.
    func scroll(_ view: NSScrollView, to part: Double) async throws {
        let hidden = (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height
        let top = -view.contentInsets.top
        view.contentView.scroll(to: NSPoint(x: view.contentView.bounds.minX, y: max(top, hidden * part)))
        view.reflectScrolledClipView(view.contentView)
        try await settle()
    }
}

/// What macOS says about scroll bars: always there and taking room (`legacy`), or over the page (`overlay`). The real
/// setting is read once a process, so its answer is replaced.
@MainActor enum ScrollBars {
    private static var style = NSScroller.Style.legacy
    private static var isReplaced = false

    static func use(_ style: NSScroller.Style) {
        self.style = style
        if !isReplaced, let method = class_getClassMethod(NSScroller.self,
                                                          #selector(getter: NSScroller.preferredScrollerStyle)) {
            isReplaced = true
            let answer: @convention(block) (AnyObject) -> Int = { _ in MainActor.assumeIsolated { Self.style.rawValue } }
            method_setImplementation(method, imp_implementationWithBlock(answer))
        }
        NotificationCenter.default.post(name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
    }
}

/// Settings › Keyboard › Keyboard navigation: Tab goes to every control. macOS reads it once a process, so its answer is
/// replaced.
@MainActor enum KeyboardNavigation {
    private static var isOn = false
    private static let replaced: Void = {
        guard let method = class_getInstanceMethod(NSApplication.self,
                                                   #selector(getter: NSApplication.isFullKeyboardAccessEnabled)) else { return }
        let answer: @convention(block) (AnyObject) -> Bool = { _ in MainActor.assumeIsolated { isOn } }
        method_setImplementation(method, imp_implementationWithBlock(answer))
    }()

    static func use(_ on: Bool) {
        replaced
        (isOn, window) = (on, nil)
    }

    /// The window Tab moves in, as if it were in front, which it never is: SwiftUI has no focus in any other.
    private static weak var window: NSWindow? { didSet { inFront } }
    private static let inFront: Void = {
        func answer(_ type: AnyClass, _ getter: String, _ block: Any) {
            guard let method = class_getInstanceMethod(type, NSSelectorFromString(getter)) else { return }
            method_setImplementation(method, imp_implementationWithBlock(block))
        }
        let isActive: @convention(block) (AnyObject) -> Bool = { _ in MainActor.assumeIsolated { window != nil } }
        let keyWindow: @convention(block) (AnyObject) -> AnyObject? = { _ in MainActor.assumeIsolated { window } }
        let isKey: @convention(block) (AnyObject) -> Bool = {
            let asked = ObjectIdentifier($0)
            return MainActor.assumeIsolated { window.map { ObjectIdentifier($0) } == asked }
        }
        answer(NSApplication.self, "isActive", isActive)
        answer(NSApplication.self, "keyWindow", keyWindow)
        answer(NSWindow.self, "isKeyWindow", isKey)
    }()

    static func take(_ new: NSWindow) {
        guard window !== new else { return }
        window = new
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: new)
        new.makeFirstResponder(new.contentView)
    }

    static func type(_ key: String, code: UInt16, in window: NSWindow) {
        for kind in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(with: kind, location: .zero, modifierFlags: [], timestamp: 0,
                                               windowNumber: window.windowNumber, context: nil, characters: key,
                                               charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)
            else { continue }
            window.sendEvent(event)
        }
    }

    /// Whether Tab and Space work in a plain list on this macOS, asked as `PretendPointer.isHeard` is.
    static func isHeard() async -> Bool {
        final class Heard { var rows: [Int] = [] }
        let heard = Heard()
        use(true)
        let window = await TestWindow.plainList { n in Button(String("Row \(n)")) { heard.rows.append(n) } }
        take(window)
        var reached: [String] = []
        for _ in 0..<3 {
            type("\t", code: 48, in: window)
            try? await Task.sleep(for: .milliseconds(100))
            reached.append(TestWindow.hasKeyboard(in: window))
        }
        type(" ", code: 49, in: window)
        try? await Task.sleep(for: .milliseconds(100))
        use(false)
        window.close()
        let isHeard = reached == ["Row 0", "Row 1", "Row 2"] && heard.rows == [2]
        if !isHeard { print("Tab reached \(reached), and Space pressed \(heard.rows)") }
        return isCovered(isHeard, "what Tab reaches on cards")
    }
}

/// Says in the log what's left out where macOS doesn't let a test at it: GitHub's isn't the one here.
func isCovered(_ isCovered: Bool, _ what: String) -> Bool {
    if !isCovered { print("NOT COVERED on this macOS: \(what)") }
    return isCovered
}

/// The pointer as a window hears of it, with the real one left alone: a window off screen never gets it.
final class PretendPointer: NSEvent {
    private var kind = NSEvent.EventType.mouseMoved, place = NSPoint.zero, area: NSTrackingArea?
    private var over: NSWindow?, number = 0
    override var type: NSEvent.EventType { kind }
    override var locationInWindow: NSPoint { place }
    override var window: NSWindow? { over }
    override var windowNumber: Int { number }
    override var trackingArea: NSTrackingArea? { area }
    override var timestamp: TimeInterval { ProcessInfo.processInfo.systemUptime }
    override var modifierFlags: NSEvent.ModifierFlags { [] }

    /// Where it is, for whoever asks its window; nil while it's off it.
    @MainActor private static var at: (window: ObjectIdentifier, place: NSPoint)?
    /// SwiftUI takes no notice of a pointer that's hidden, as it is while someone types, and may ask where it is.
    private static let answers: Void = {
        if let method = class_getClassMethod(NSCursor.self, NSSelectorFromString("_isHidden")) {
            let no: @convention(block) (AnyObject) -> Bool = { _ in false }
            method_setImplementation(method, imp_implementationWithBlock(no))
        }
        let asked = #selector(getter: NSWindow.mouseLocationOutsideOfEventStream)
        if let method = class_getInstanceMethod(NSWindow.self, asked) {
            let real = unsafeBitCast(method_getImplementation(method),
                                     to: (@convention(c) (AnyObject, Selector) -> NSPoint).self)
            let place: @convention(block) (AnyObject) -> NSPoint = { window in
                let id = ObjectIdentifier(window)
                return MainActor.assumeIsolated { at?.window == id ? at?.place : nil } ?? real(window, asked)
            }
            method_setImplementation(method, imp_implementationWithBlock(place))
        }
    }()

    /// To a place in the view's window, or off it: told, as AppKit would, to whoever follows it there. That can be a view
    /// further in too.
    @MainActor static func move(to place: NSPoint?, in view: NSView) {
        answers
        at = view.window.flatMap { window in place.map { (ObjectIdentifier(window), $0) } }
        for (view, area) in followers(in: view) {
            func event(_ kind: NSEvent.EventType) -> NSEvent {
                let event = PretendPointer()
                (event.kind, event.place) = (kind, place ?? NSPoint(x: -10, y: -10))
                (event.over, event.number, event.area) = (view.window, view.window?.windowNumber ?? 0, area)
                return event
            }
            guard let owner = area.owner as? NSResponder else { continue }
            if let place, view.visibleRect.contains(view.convert(place, from: nil)) {
                owner.mouseEntered(with: event(.mouseEntered))
                owner.mouseMoved(with: event(.mouseMoved))
            } else {
                owner.mouseExited(with: event(.mouseExited))
            }
        }
    }

    /// Who follows the pointer in a view and those in it. Brought up to date first, even where some do already:
    /// SwiftUI has one for the pointer's shape and another for hovering.
    @MainActor private static func followers(in view: NSView) -> [(NSView, NSTrackingArea)] {
        view.updateTrackingAreas()
        return view.trackingAreas.map { (view, $0) } + view.subviews.flatMap(followers)
    }

    @MainActor static func news(in view: NSView) -> String {
        func name(_ thing: Any?) -> String { thing.map { String("\(Swift.type(of: $0))".prefix(60)) } ?? "nothing" }
        let there = at.map { name(view.hitTest($0.place)) } ?? "nothing"
        let who = followers(in: view).map { "\(name($0)) \($0.visibleRect), told: \(name($1.owner))" }
        return "pointer at \(at.map { "\($0.place)" } ?? "none"), on \(there); followed by:\n\(who.joined(separator: "\n"))"
    }

    /// Whether SwiftUI hears of it on this macOS, asked of a view with nothing of ytms in it. So a test that needs it is
    /// skipped where macOS is why, with a line in the log, and one that runs and fails is about ytms.
    @MainActor static func isHeard() async -> Bool {
        final class Heard { var pointer = false }
        let heard = Heard(), size = NSSize(width: 100, height: 100)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered,
                              defer: false)
        window.isReleasedWhenClosed = false
        let view = NSHostingView(rootView: Color.red.onHover { if $0 { heard.pointer = true } })
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        for _ in 0..<20 where !heard.pointer {
            try? await Task.sleep(for: .milliseconds(50))
            move(to: NSPoint(x: 50, y: 50), in: view)
        }
        move(to: nil, in: view)
        window.close()
        return isCovered(heard.pointer, "what rows and cards show under the pointer")
    }
}

/// Ends the run, saying what it was doing, if `body` isn't done in `seconds`: a test whose own thread is stuck in
/// SwiftUI's layout can't fail, only hang.
@MainActor func unlessStuck<T>(_ what: String, seconds: Double = 180, _ body: () async throws -> T) async rethrows -> T {
    let stuck = DispatchWorkItem { @Sendable in   // off the main thread, which is the one that's stuck
        FileHandle.standardError.write(Data("✘ ytms froze for \(Int(seconds)) s: \(what)\n".utf8))
        exit(1)
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: stuck)
    defer { stuck.cancel() }
    return try await body()
}
