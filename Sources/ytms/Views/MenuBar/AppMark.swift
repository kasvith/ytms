import AppKit

/// The app icon's mark, two songs flowing into one, as a template image for the menu bar (it takes
/// the bar's colour, light or dark). The second song's line is half strength, as in the icon.
@MainActor
enum AppMark {
    static let image = mark(badged: false)
    /// The mark with a dot at its top right: an update the user hasn't looked at. Drawn into the image
    /// because the status item shows only the label's image, never a SwiftUI overlay. Same size as
    /// `image`, so nothing beside it shifts.
    static let badged = mark(badged: true)

    private static func mark(badged: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            // The icon's 24-point drawing, scaled to fit.
            let scale = rect.width / 24
            func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * scale, y: y * scale) }
            func stroke(_ path: NSBezierPath, alpha: CGFloat) {
                path.lineWidth = 2.8 * scale
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                NSColor.black.withAlphaComponent(alpha).setStroke()
                path.stroke()
            }
            let joining = NSBezierPath()
            joining.move(to: point(18.7, 4))
            joining.curve(to: point(12, 15.3), controlPoint1: point(18.7, 9.8), controlPoint2: point(12, 10.3))
            stroke(joining, alpha: 0.5)
            let playing = NSBezierPath()
            playing.move(to: point(5.3, 4))
            playing.curve(to: point(12, 15.3), controlPoint1: point(5.3, 9.8), controlPoint2: point(12, 10.3))
            playing.line(to: point(12, 20))
            stroke(playing, alpha: 1)
            if badged {
                // A ring knocked out of the mark around the dot, so it reads as a badge.
                let dot = NSRect(x: 13, y: 0, width: 5, height: 5)
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSColor.black.setFill()
                NSBezierPath(ovalIn: dot).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = badged ? "ytms, update available" : "ytms"
        return image
    }
}
