import Foundation
import Testing
@testable import ytms

struct CrossfadeTests {
    @Test func equalPowerKeepsTheSummedLoudnessSteady() {
        for t in stride(from: 0.0, through: 1.0, by: 0.05) {
            let g = Crossfade.gains(at: t, curve: .equalPower)
            #expect(abs(g.out * g.out + g.in * g.in - 1) < 0.0001)
        }
    }

    @Test(arguments: FadeCurve.allCases)
    func everyCurveStartsOnTheOldSongAndEndsOnTheNew(_ curve: FadeCurve) {
        let start = Crossfade.gains(at: 0, curve: curve), end = Crossfade.gains(at: 1, curve: curve)
        #expect(abs(start.out - 1) < 0.0001 && abs(start.in) < 0.0001)
        #expect(abs(end.out) < 0.0001 && abs(end.in - 1) < 0.0001)
        let beyond = Crossfade.gains(at: 1.4, curve: curve)
        #expect(beyond.out == end.out && beyond.in == end.in)
    }

    @Test func exceptions() {
        var settings = CrossfadeSettings()
        #expect(Crossfade.length(reason: .natural, settings: settings, sameAlbum: false) == 6)
        #expect(Crossfade.length(reason: .natural, settings: settings, sameAlbum: true) == nil)
        #expect(Crossfade.length(reason: .skip, settings: settings, sameAlbum: true) == Crossfade.quickFade)

        settings.gaplessAlbums = false
        #expect(Crossfade.length(reason: .natural, settings: settings, sameAlbum: true) == 6)
        settings.quickFadeOnSkip = false
        #expect(Crossfade.length(reason: .skip, settings: settings, sameAlbum: false) == nil)
        settings.enabled = false
        #expect(Crossfade.length(reason: .natural, settings: settings, sameAlbum: false) == nil)
    }

    /// The menu bar's picker: Off keeps the length for when it's turned back on.
    @Test func lengthOrOff() {
        var settings = CrossfadeSettings()
        settings.lengthOrOff = 0
        #expect(!settings.enabled && settings.length == 6 && settings.lengthOrOff == 0)
        settings.lengthOrOff = 8
        #expect(settings.enabled && settings.length == 8)
    }
}
