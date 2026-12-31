// What take.mjs does to ytms-e2e from outside, through Accessibility: place its window, press what's in it, and take
// its picture. Only its own windows are in one, whatever is over them; the person's pointer and keyboard stay theirs.
import AppKit
import ApplicationServices
import ScreenCaptureKit

let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.kasvith.ytms.e2e")[0]
let root = AXUIElementCreateApplication(app.processIdentifier)
var words = Array(CommandLine.arguments.dropFirst())
let verb = words.removeFirst()

func value(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    AXUIElementCopyAttributeValue(element, name as CFString, &value)
    return value
}
func text(_ element: AXUIElement, _ name: String) -> String { value(element, name) as? String ?? "" }
func children(_ element: AXUIElement) -> [AXUIElement] { value(element, "AXChildren") as? [AXUIElement] ?? [] }
func all(_ element: AXUIElement) -> [AXUIElement] { [element] + children(element).flatMap(all) }
func fail(_ why: String) -> Never { FileHandle.standardError.write(Data("\(why)\n".utf8)); exit(1) }
func label(_ element: AXUIElement) -> String {
    let names = ["AXDescription", "AXTitle", "AXPlaceholderValue", "AXValue"]
    return names.lazy.map { text(element, $0) }.first { !$0.isEmpty } ?? ""
}
var windows: [AXUIElement] { value(root, "AXWindows") as? [AXUIElement] ?? [] }

/// The first thing called `name`, or the one of that name after so many others.
func element(_ name: String, _ skip: Int = 0) -> AXUIElement {
    AXUIElementSetAttributeValue(root, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    for _ in 0..<30 {
        let found = windows.flatMap(all).filter { label($0) == name || label($0).hasPrefix(name + ",") }
        if found.count > skip { return found[skip] }
        usleep(100_000)
    }
    fail("There's no \(name).")
}

switch verb {
case "place":   // width height [title]: on the sharpest display, its top left corner a little in from the display's:
                // under a maximised window's rounded corner, so macOS still calls it seen, and the app's video loads
    let screen = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }!
    guard screen.backingScaleFactor > 1 else { fail("This needs a Retina display.") }
    let top = NSScreen.screens[0].frame.maxY - screen.visibleFrame.maxY
    var origin = CGPoint(x: screen.visibleFrame.minX + 10, y: top + 10)
    var size = CGSize(width: Double(words[0])!, height: Double(words[1])!)
    guard let window = windows.first(where: { words.count < 3 || text($0, "AXTitle") == words[2] }) else {
        fail("No window.")
    }
    for _ in 0..<2 {   // twice: the first size is held to the display it was on
        AXUIElementSetAttributeValue(window, "AXPosition" as CFString, AXValueCreate(.cgPoint, &origin)!)
        let wanted = AXValueCreate(.cgSize, &size)!
        if size.width > 0 { AXUIElementSetAttributeValue(window, "AXSize" as CFString, wanted) }
        usleep(200_000)
    }
case "press": AXUIElementPerformAction(element(words[0], words.count > 1 ? Int(words[1])! : 0), "AXPress" as CFString)
case "list": for e in windows.flatMap(all) where !label(e).isEmpty { print(text(e, "AXRole"), label(e)) }
case "shot":   // file [title]: every window it has open, as macOS puts them together, and nothing behind them
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    let mine = content.windows.filter { $0.owningApplication?.processID == app.processIdentifier }
        .sorted { $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height }
    guard let main = mine.first(where: { words.count > 1 && $0.title == words[1] }) ?? mine.first,
          let display = content.displays.first(where: { $0.frame.contains(main.frame.origin) }) else {
        fail("No window to see.")
    }
    let shows = mine.filter { $0.frame.intersects(main.frame) }
    let filter = SCContentFilter(display: display, including: shows)
    let how = SCStreamConfiguration()
    how.sourceRect = main.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
    how.width = Int(main.frame.width * 2)
    how.height = Int(main.frame.height * 2)
    how.showsCursor = false
    how.backgroundColor = .clear
    how.ignoreShadowsDisplay = false
    let picture = try await withCheckedThrowingContinuation { (done: CheckedContinuation<CGImage, any Error>) in
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: how) { image, error in
            if let image { done.resume(returning: image) } else {
                done.resume(throwing: error ?? CocoaError(.fileReadUnknown))
            }
        }
    }
    let png = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])!
    try png.write(to: URL(filePath: words[0]))
default: fail("What's \(verb)?")
}
