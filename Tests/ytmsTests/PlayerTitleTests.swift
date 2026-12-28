import Foundation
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
}
