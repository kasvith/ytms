import AVFoundation
import SwiftUI
import Testing
import YTMKit
@testable import ytms

/// The picture keeps to the sound. Plays a silent file and a grey film made here.
@MainActor @Suite(.serialized)
final class VideoPictureTests {
    private let files = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var running: Task<Void, Never>?
    /// The film's own, and what else a video has.
    private nonisolated static let sizes = [(3840, 2160), (1920, 1080), (1280, 720), (640, 360), (426, 240)].map(VideoSize.init)

    init() throws { try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true) }
    deinit {
        running?.cancel()
        try? FileManager.default.removeItem(at: files)
    }

    @Test func staysWithTheSound() async throws {
        let (sound, picture) = try await playing([video("a"), video("b")])
        watch(picture, sound)
        try await wait { picture.state == .showing && self.inStep(picture, sound) }
        let first = try #require(picture.player)
        #expect(first.isMuted && first !== sound.sounding)

        sound.seek(to: 40)
        try await wait { sound.sounding.currentTime().seconds > 40 && self.inStep(picture, sound) }

        // The deck's own, not the setting: that's saved, and other tests play too.
        (sound.sounding.defaultRate, sound.sounding.rate) = (1.5, 1.5)
        try await wait { first.rate == 1.5 && self.inStep(picture, sound) }
        for _ in 0..<20 {   // and stays there: its own sound, starting late, once put it off again each time
            try await Task.sleep(for: .milliseconds(50))
            #expect(inStep(picture, sound))
        }

        // Covered for a moment, it goes on; for longer, it goes.
        watch(picture, sound, isSeen: false)
        try await Task.sleep(for: .milliseconds(200))
        watch(picture, sound)
        sound.seek(to: 50)
        try await wait { sound.sounding.currentTime().seconds > 50 && self.inStep(picture, sound) }
        #expect(picture.player === first)

        sound.togglePlay()
        try await wait { first.rate == 0 }
        sound.seek(to: 10)   // paused, the picture goes there too
        try await wait { abs(first.currentTime().seconds - 10) < 0.3 }
        sound.togglePlay()
        try await wait { first.rate == 1.5 && self.inStep(picture, sound) }

        sound.next()
        try await wait { picture.player !== first && picture.state == .showing && self.inStep(picture, sound) }
        sound.togglePlay()
    }

    /// From one chapter to the next before the first has loaded. The picture was set going at the second place, and first
    /// fetched all there is between them: still for 39 s.
    @Test func goesStraightToWhereTheSoundIs() async throws {
        let film = try SlowFilm(), silence = try silence(seconds: SlowFilm.seconds)
        try await wait { film.url != nil }
        let url = film.url
        let sound = Player(resolve: { _ in .local(silence, duration: SlowFilm.seconds, loudnessDb: nil) })
        sound.volume = 0
        sound.play([video("a")])
        try await wait { sound.sounding.currentTime().seconds > 0 }
        let picture = VideoPicture(playlist: { _ in url }, sizes: { _ in Self.sizes })
        watch(picture, sound)
        try await wait { picture.player != nil }
        let layer = AVPlayerLayer(player: picture.player)   // shown nowhere, a seek in a list of pieces never ends
        try await wait { picture.state == .showing && self.inStep(picture, sound) }

        sound.seek(to: 100)
        try await wait { film.asked.contains { $0 > 80 } }   // so early that the sound is well on its way before it's there
        sound.seek(to: 500)
        try await wait { sound.sounding.currentTime().seconds > 500 && self.inStep(picture, sound) && self.isLoaded(picture) }
        #expect(film.asked.filter { (300..<480).contains($0) } == [], "what's between isn't needed")
        layer.player = nil
        sound.togglePlay()
    }

    @Test func onlyWhatMovesAndOnlyWhenWanted() async throws {
        let (sound, picture) = try await playing([video("a")])
        await picture.run(with: sound, isSeen: true, isWanted: false)
        #expect(picture.isAvailable == true && picture.state == .off && picture.player == nil)
        await picture.run(with: sound, isSeen: false, isWanted: true)
        #expect(picture.state == .off && picture.player == nil, "fetched where nobody sees it")

        let still = VideoPicture(playlist: { _ in URL(filePath: "/still") }, sizes: { _ in [] })
        #expect(still.mayShow(sound.current))
        await still.run(with: sound, isSeen: true, isWanted: true)
        #expect(still.isAvailable == false && still.state == .off && !still.mayShow(sound.current))
        sound.togglePlay()
    }

    /// Whatever YouTube calls it: a DJ set in a queue saved as a song has its video too.
    @Test func aVideoThatIsCalledASong() async throws {
        let sound = try await playingSong(), film = try await film()
        let picture = VideoPicture(playlist: { _ in film }, sizes: { _ in Self.sizes })
        #expect(!picture.mayShow(sound.current), "room kept for what's likely only a song")
        watch(picture, sound)
        try await wait { picture.state == .showing && self.inStep(picture, sound) }
        #expect(picture.isAvailable == true && picture.mayShow(sound.current))
        sound.togglePlay()
    }

    /// A song has a playlist too, with its cover for a picture. Looking at that never shows, nor that it failed.
    @Test func aSongStaysASong() async throws {
        let sound = try await playingSong()
        let still = VideoPicture(playlist: { _ in URL(filePath: "/still") }, sizes: { _ in [] })
        await still.run(with: sound, isSeen: true, isWanted: true)
        #expect(still.isAvailable == false && still.state == .off && !still.mayShow(sound.current))

        let offline = VideoPicture(playlist: { _ in throw URLError(.notConnectedToInternet) })
        await offline.run(with: sound, isSeen: true, isWanted: true)
        #expect(offline.state == .off && !offline.mayShow(sound.current))
        sound.togglePlay()

        // Not asked for before it plays.
        let paused = Player(resolve: { _ in throw CancellationError() })
        paused.restore(SavedQueue(items: [song("a")], index: 0, position: 0, source: nil))
        let waiting = VideoPicture(playlist: { _ in
            Issue.record("asked for a song's video before it plays")
            return nil
        })
        await waiting.run(with: paused, isSeen: true, isWanted: true)
        #expect(waiting.state == .off && !waiting.mayShow(paused.current))
    }

    @Test func guessesByTheCover() {
        func saved(_ cover: String) -> QueueItem {
            QueueItem(videoID: "a", title: "a", artist: "", artworkURL: URL(string: cover))
        }
        #expect(saved("https://i.ytimg.com/vi/a/hqdefault.jpg").mayHaveVideo)
        #expect(!saved("https://yt3.googleusercontent.com/a=w544-h544").mayHaveVideo)
    }

    /// The picture's height on the display, in pixels, and the one fetched for it.
    @Test(arguments: [(158, 360), (338, 720), (440, 1080), (676, 1080), (1080, 1080), (1440, 1440), (1701, 2160)])
    func sharpEnough(_ shown: CGFloat, _ fetched: CGFloat) {
        #expect(VideoPicture.sharpness(for: shown) == fetched)
    }

    /// A sharper one takes over by itself. All that's loaded of the sharp one would play on first, so a softer one is
    /// loaded anew. The film is 360p.
    @Test func showsTheSizePicked() async throws {
        let (sound, picture) = try await playing([video("a")])
        picture.pixels = CGSize(width: 780, height: 439)
        watch(picture, sound)
        try await wait { picture.state == .showing && picture.lines == 360 }
        let first = try #require(picture.player), item = try #require(first.currentItem)
        #expect(picture.hasSizes && item.preferredMaximumResolution == CGSize(width: 1920, height: 1080), "Auto, by its size")

        picture.quality = 720
        #expect(item.preferredMaximumResolution == CGSize(width: 1280, height: 720))
        picture.quality = 1440   // it hasn't got that: its next one down
        #expect(item.preferredMaximumResolution == CGSize(width: 1920, height: 1080))
        picture.pixels = CGSize(width: 280, height: 158)   // a small window's
        #expect(item.preferredMaximumResolution == CGSize(width: 1920, height: 1080), "it's picked, whatever it's shown at")
        picture.quality = 0
        #expect(item.preferredMaximumResolution == CGSize(width: 640, height: 360))
        try await Task.sleep(for: .milliseconds(200))
        #expect(picture.player === first, "loaded anew for nothing")

        picture.quality = 240
        try await wait { picture.player !== first && picture.state == .showing && self.inStep(picture, sound) }
        #expect(picture.player?.currentItem?.preferredMaximumResolution == CGSize(width: 426, height: 240))
        #expect(sound.isPlaying)
        sound.togglePlay()
    }

    /// Auto says what it has got to; what's picked is ticked, or the size that's shown for it.
    @Test func theMenuSaysWhatShows() async throws {
        let (sound, picture) = try await playing([video("a")])
        watch(picture, sound)
        try await wait { picture.lines != nil }
        let before = UserDefaults.standard.object(forKey: VideoPicture.qualityKey)
        defer { UserDefaults.standard.set(before, forKey: VideoPicture.qualityKey) }
        func items(_ quality: Int) throws -> [NSMenuItem] {
            UserDefaults.standard.set(quality, forKey: VideoPicture.qualityKey)
            let menu = NSHostingMenu(rootView: VideoQualityMenu(picture: picture))
            menu.update()
            let sub = try #require(menu.items.first?.submenu)
            sub.update()
            return sub.items
        }
        #expect(try items(0).map(\.title) == ["Auto (360p)", "", "2160p", "1080p", "720p", "360p"])
        #expect(try items(0).filter { $0.state == .on }.map(\.title) == ["Auto (360p)"])
        #expect(try items(720).filter { $0.state == .on }.map(\.title) == ["720p"])
        #expect(try items(720).first?.title == "Auto")
        #expect(try items(1440).filter { $0.state == .on }.map(\.title) == ["1080p"], "the next one down")
        #expect(try items(0).compactMap(\.badge?.stringValue) == ["4K"])
        sound.togglePlay()
    }

    /// The sound plays on, and trying again asks for the video anew.
    @Test func saysSoWhenItDoesNotLoad() async throws {
        let film = try await film()
        let (sound, _) = try await playing([video("a")])
        let asked = Counter()
        let picture = VideoPicture(playlist: { _ in
            await asked.add() == 1 ? URL(filePath: "/not-there.mov") : film
        }, sizes: { _ in Self.sizes })
        await picture.run(with: sound, isSeen: true, isWanted: true)
        #expect(picture.state == .failed && sound.isPlaying)
        watch(picture, sound)
        picture.tryAgain()
        try await wait { picture.state == .showing }
        sound.togglePlay()
    }

    // MARK: -

    private actor Counter {
        private var count = 0
        func add() -> Int {
            count += 1
            return count
        }
    }

    private func video(_ id: String) -> QueueItem {
        QueueItem(videoID: id, title: id, artist: "", duration: 60, isVideo: true)
    }

    private func song(_ id: String) -> QueueItem { QueueItem(videoID: id, title: id, artist: "", duration: 60) }

    private func playingSong() async throws -> Player {
        let silence = try silence()
        let sound = Player(resolve: { _ in .local(silence, duration: 60, loudnessDb: nil) })
        sound.volume = 0
        sound.play([song("a")])
        try await wait { sound.sounding.currentTime().seconds > 0 }
        return sound
    }

    private func playing(_ songs: [QueueItem]) async throws -> (Player, VideoPicture) {
        let silence = try silence(), film = try await film()
        let sound = Player(resolve: { _ in .local(silence, duration: 60, loudnessDb: nil) })
        sound.volume = 0
        sound.play(songs)
        try await wait { sound.sounding.currentTime().seconds > 0 }
        return (sound, VideoPicture(playlist: { _ in film }, sizes: { _ in Self.sizes }))
    }

    /// As the view does: run again each time what it needs has changed.
    private func watch(_ picture: VideoPicture, _ sound: Player, isSeen: Bool = true) {
        running?.cancel()
        running = Task {
            var last: (need: VideoPicture.Need, run: Task<Void, Never>)?
            await observeChanges { picture.need(sound, isSeen: isSeen, isWanted: true) } _: { need in
                guard need != last?.need else { return }
                last?.run.cancel()
                last = (need, Task { await picture.run(with: sound, isSeen: isSeen, isWanted: true) })
            }
            last?.run.cancel()
        }
    }

    private func inStep(_ picture: VideoPicture, _ sound: Player) -> Bool {
        guard let player = picture.player, player.rate != 0 else { return false }
        return abs(player.currentTime().seconds - sound.sounding.currentTime().seconds) < 0.08
    }

    /// Set going where it has nothing, it says it plays, and stands still.
    private func isLoaded(_ picture: VideoPicture) -> Bool {
        guard let player = picture.player, let item = player.currentItem else { return false }
        return item.loadedTimeRanges.contains { $0.timeRangeValue.containsTime(player.currentTime()) }
    }

    private func silence(seconds: Double = 60) throws -> URL {
        let url = files.appending(path: "silence\(Int(seconds)).wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let samples = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(8000 * seconds)))
        samples.frameLength = samples.frameCapacity
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: samples)
        return url
    }

    /// A minute of grey, four pictures a second, as JPEGs: no Mac is without that encoder. With a sound to choose, as
    /// YouTube's have.
    private func film() async throws -> URL {
        let url = files.appending(path: "film.mov")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let writer = try AVAssetWriter(url: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.jpeg, AVVideoWidthKey: 640, AVVideoHeightKey: 360
        ])
        let pictures = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        writer.add(input)
        let silence = AVURLAsset(url: try silence())
        let track = try #require(try await silence.loadTracks(withMediaType: .audio).first)
        let reader = try AVAssetReader(asset: silence), samples = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(samples)
        reader.startReading()
        let voice = AVAssetWriterInput(mediaType: .audio, outputSettings: nil,
                                       sourceFormatHint: try await track.load(.formatDescriptions).first)
        writer.add(voice)
        writer.add(AVAssetWriterInputGroup(inputs: [voice], defaultInput: voice))
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        var grey: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 360, kCVPixelFormatType_32BGRA, nil, &grey)
        let picture = try #require(grey)
        var next = samples.copyNextSampleBuffer()
        for n in 0..<240 {
            while let sound = next, sound.presentationTimeStamp.seconds <= Double(n) / 4 {
                try await wait { voice.isReadyForMoreMediaData }
                voice.append(sound)
                next = samples.copyNextSampleBuffer()
            }
            try await wait { input.isReadyForMoreMediaData }
            pictures.append(picture, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: 4))
        }
        voice.markAsFinished()
        input.markAsFinished()
        await writer.finishWriting()
        return url
    }
}
