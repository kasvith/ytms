import AVFoundation
import Foundation
import Testing
import YTMKit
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

struct SmartCrossfadeTests {
    /// Half a second of silence, a second of tone, then a quiet fade-out tail under −50 dBFS: the
    /// music is the tone.
    @Test func findsWhereTheMusicIs() throws {
        let rate = 1000.0
        let silence = [Float](repeating: 0, count: 500)
        let tone = (0..<1000).map { Float(0.5 * sin(Double($0) * 0.3)) }
        let tail = [Float](repeating: 0.001, count: 700)   // −60 dBFS
        let stereo = (silence + tone + tail).flatMap { [$0, $0] }
        let span = try #require(MusicEdges.loudSpan(stereo, channels: 2, rate: rate))
        #expect(abs(span.lowerBound - 0.5) < 0.051 && abs(span.upperBound - 1.5) < 0.051)
        #expect(MusicEdges.loudSpan(silence + tail, channels: 1, rate: rate) == nil)
    }

    /// As many songs looked into at once as the Mac has cores took every thread Swift's tasks run on, one of which macOS
    /// needed to decode them: nothing went on, for ever. On a Mac with three cores, the first song and the next were enough.
    @Test func looksIntoManySongsAtOnce() async throws {
        let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: file) }
        try writeTone(to: file)
        // Nothing else could say so: with those threads gone, no test goes on, nor what's on a global queue.
        let stuck = DispatchWorkItem { @Sendable in
            FileHandle.standardError.write(Data("✘ looksIntoManySongsAtOnce: no thread is left for Swift's tasks\n".utf8))
            exit(1)
        }
        DispatchQueue(label: "stuck").asyncAfter(deadline: .now() + 30, execute: stuck)
        defer { stuck.cancel() }
        let song = ResolvedStream.local(file, duration: 2, loudnessDb: nil)
        let starts = await withTaskGroup(of: Double?.self) { songs in
            for _ in 0..<2 * ProcessInfo.processInfo.activeProcessorCount {
                songs.addTask { await MusicEdges.find(song, atEnd: false) }
            }
            return await songs.reduce(into: []) { $0.append($1) }
        }
        #expect(starts.allSatisfy { abs(($0 ?? 0) - 1) < 0.11 }, "a second of silence, then the tone: \(starts)")
    }

    private func writeTone(to file: URL) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let sound = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 88_200))
        sound.frameLength = 88_200
        let samples = try #require(sound.floatChannelData)[0]
        for n in 0..<88_200 { samples[n] = n < 44_100 ? 0 : 0.5 * sin(Float(n) * 0.06) }
        try AVAudioFile(forWriting: file, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
                                                     AVNumberOfChannelsKey: 1]).write(from: sound)
    }

    /// Settings saved before Start the fade existed keep everything else, and start Smart.
    @Test func olderSettingsStillLoad() throws {
        let old = #"{"enabled":true,"length":3,"curve":"linear","gaplessAlbums":false,"quickFadeOnSkip":true}"#
        let settings = try JSONDecoder().decode(CrossfadeSettings.self, from: Data(old.utf8))
        #expect(settings.length == 3 && settings.curve == .linear && !settings.gaplessAlbums && settings.start == .smart)
    }
}
