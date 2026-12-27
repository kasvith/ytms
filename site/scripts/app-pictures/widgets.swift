// The desktop widgets' own views (Sources/ytmsWidgets) at their sizes, on their cover's blur, for take.mjs: macOS gives
// no way to take a picture of a widget without putting it on someone's desktop.
//   widgets <snapshot folder's home> <out folder>
import AppKit
import SwiftUI

@main struct Pictures {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        guard let snapshot = WidgetSnapshot.read(), let song = snapshot.song else { fatalError("no snapshot") }
        let screen = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }!
        let views: KeyValuePairs = [
            "small": AnyView(SmallPlayer(song: song, isPlaying: true)),
            "medium": AnyView(MediumPlayer(snapshot: snapshot, song: song)),
            "large": AnyView(LargePlayer(snapshot: snapshot, song: song)),
        ]
        for (n, (name, view)) in views.enumerated() {
            let size = CGSize(width: name == "small" ? 164 : 344, height: name == "large" ? 344 : 164)
            let place = NSPoint(x: screen.frame.minX + 40 + Double(n) * 360, y: screen.frame.minY + 200)
            let window = NSWindow(contentRect: NSRect(origin: place, size: size), styleMask: .borderless,
                                  backing: .buffered, defer: false)
            (window.isOpaque, window.backgroundColor, window.hasShadow) = (false, .clear, false)
            window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            window.ignoresMouseEvents = true
            window.contentView = NSHostingView(rootView: view
                .foregroundStyle(.white)
                .padding(16)
                .frame(width: size.width, height: size.height)
                .background { Backdrop(cover: song.cover) }
                .clipShape(.rect(cornerRadius: 22, style: .continuous))
                .environment(\.controlActiveState, .key))
            window.orderFrontRegardless()
            RunLoop.main.run(until: .now + 0.6)
            let camera = Process()
            camera.executableURL = URL(filePath: "/usr/sbin/screencapture")
            let file = "\(CommandLine.arguments[1])/widget-\(name).png"
            camera.arguments = ["-x", "-o", "-l\(window.windowNumber)", file]
            try camera.run()
            camera.waitUntilExit()
        }
    }
}
