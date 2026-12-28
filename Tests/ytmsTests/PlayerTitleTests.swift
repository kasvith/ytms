import AppKit
import SwiftUI
import Testing
@testable import ytms

@Suite struct PlayerTitleTests {
    /// The longer the title, the slower it got going: half a second on its way, one with 200 pt out of sight had moved 7.
    @Test(arguments: [20.0, 60, 200, 600]) @MainActor func aLongTitleSetsOffAsSoonAsAShortOne(way: Double) {
        let (curve, seconds) = PlayerTitle.trip(way)
        func moved(after time: Double) -> Double { way * curve.value(at: min(1, time / seconds)) }
        #expect(moved(after: 0.5) > min(way, 20) * 0.6, "\(moved(after: 0.5)) pt")
        #expect(moved(after: 0.05) < 2, "it doesn't jerk")
        #expect(moved(after: seconds) == way)
    }

    /// Drawn from pixel to pixel, it stuttered: three steps in its first tenth of a second, on a screen that shows ten.
    @Test @MainActor func itMovesBetweenPixelsToo() throws {
        func picture(moved: CGFloat) throws -> Data {
            let title = MovingTitle(title: "Letters from the Long Way Home", isPointed: true, hidden: .constant(90),
                                    moved: moved)
            let view = NSHostingView(rootView: title.frame(width: 100, height: 20))
            view.frame.size = CGSize(width: 100, height: 20)
            view.layoutSubtreeIfNeeded()
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return try #require(bitmap.tiffRepresentation)
        }
        // Quarters: macOS 26 doesn't tell all eighths apart. From pixel to pixel, they're three pictures at most.
        let pictures = try [20, 20.25, 20.5, 20.75].map(picture)
        #expect(Set(pictures).count == 4)
        #expect(try picture(moved: 20) == pictures[0], "the same place, the same picture")
    }
}
