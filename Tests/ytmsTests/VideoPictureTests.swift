import AVFoundation
import Testing
import YTMKit
@testable import ytms

/// The picture keeps to the sound. Plays a silent file and a grey film made here.
@MainActor @Suite(.serialized)
final class VideoPictureTests {
    private let files = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var running: Task<Void, Never>?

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

    @Test func onlyWhatMovesAndOnlyWhenWanted() async throws {
        let (sound, picture) = try await playing([video("a")])
        await picture.run(with: sound, isSeen: true, isWanted: false)
        #expect(picture.isAvailable == true && picture.state == .off && picture.player == nil)
        await picture.run(with: sound, isSeen: false, isWanted: true)
        #expect(picture.state == .off && picture.player == nil, "fetched where nobody sees it")

        let still = VideoPicture(playlist: { _ in URL(filePath: "/still") }, isMoving: { _ in false })
        #expect(still.mayShow(sound.current))
        await still.run(with: sound, isSeen: true, isWanted: true)
        #expect(still.isAvailable == false && still.state == .off && !still.mayShow(sound.current))
        sound.togglePlay()
    }

    /// A song has a playlist too, with its cover for a picture: it isn't even asked for.
    @Test func neverForASong() async throws {
        let sound = Player(resolve: { _ in throw CancellationError() })
        let picture = VideoPicture(playlist: { _ in
            Issue.record("asked for a song's video")
            return nil
        }, isMoving: { _ in true })
        sound.restore(SavedQueue(items: [QueueItem(videoID: "a", title: "a", artist: "")], index: 0, position: 0, source: nil))
        await picture.run(with: sound, isSeen: true, isWanted: true)
        #expect(picture.isAvailable == false && picture.state == .off)
    }

    /// The sound plays on, and trying again asks for the video anew.
    @Test func saysSoWhenItDoesNotLoad() async throws {
        let film = try await film()
        let (sound, _) = try await playing([video("a")])
        let asked = Counter()
        let picture = VideoPicture(playlist: { _ in
            await asked.add() == 1 ? URL(filePath: "/not-there.mov") : film
        }, isMoving: { _ in true })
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

    private func playing(_ songs: [QueueItem]) async throws -> (Player, VideoPicture) {
        let silence = try silence(), film = try await film()
        let sound = Player(resolve: { _ in .local(silence, duration: 60, loudnessDb: nil) })
        sound.volume = 0
        sound.play(songs)
        try await wait { sound.sounding.currentTime().seconds > 0 }
        return (sound, VideoPicture(playlist: { _ in film }, isMoving: { _ in true }))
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

    private func silence() throws -> URL {
        let url = files.appending(path: "silence.wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let samples = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000 * 60))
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
            AVVideoCodecKey: AVVideoCodecType.jpeg, AVVideoWidthKey: 64, AVVideoHeightKey: 36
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
        CVPixelBufferCreate(nil, 64, 36, kCVPixelFormatType_32BGRA, nil, &grey)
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
