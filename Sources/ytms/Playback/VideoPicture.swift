import AVFoundation
import Observation
import VideoToolbox
import YTMKit

/// The picture of what's playing, where that's a video: a podcast, a DJ set, a music video, a live stream. Each place
/// that shows it (Now Playing, the mini player) has its own, and it's only fetched while that can be seen.
///
/// The sound stays as it is, so switching never breaks it: the picture is a second player, muted, on the same upload's
/// video, started and kept on the sound's clock. A live stream's sound comes from the video's playlist to begin with,
/// so there the deck itself is shown.
@MainActor @Observable
final class VideoPicture {
    /// The one choice between listening and watching, for everything that plays. Off until it's made.
    static let key = "showsVideo"

    enum State { case off, loading, showing, failed }

    /// What `run` goes by. When any of it changes, it's run again.
    struct Need: Hashable {
        let song: UUID?
        let stream: URL?
        let isResolving: Bool
        let isSeen: Bool
        let isWanted: Bool
        let tries: Int
    }

    /// The song `isAvailable` is about, and its video, found on which try.
    private struct Found {
        let song: UUID
        let url: URL?
        let tries: Int
    }

    /// Whether what plays is a video that moves. Nil until that's known.
    private(set) var isAvailable: Bool?
    private(set) var state = State.off
    /// It shows, or did until the song before ended: the next one's loads in a frame of the same shape.
    private(set) var isWide = false
    /// What to show: nothing of it shows before `state` says so.
    private(set) var player: AVPlayer?
    private var tries = 0
    /// How many pixels it's shown in: how sharp a picture to fetch goes by that.
    @ObservationIgnored var pixels = CGSize.zero {
        didSet { if pixels != oldValue { own?.currentItem?.preferredMaximumResolution = resolution } }
    }
    @ObservationIgnored private var own: AVPlayer?
    /// How long before the sound gets there the picture is put somewhere, in seconds: longer once that wasn't enough.
    @ObservationIgnored private var lead = 0.5
    /// What it was showing for.
    @ObservationIgnored private var shown: Need?
    @ObservationIgnored private var found: Found?
    @ObservationIgnored private let playlist: @Sendable (String) async throws -> URL?
    @ObservationIgnored private let isMoving: @Sendable (URL) async throws -> Bool

    init(playlist: @escaping @Sendable (String) async throws -> URL? = { try await ytm.videoPlaylist(videoID: $0) },
         isMoving: @escaping @Sendable (URL) async throws -> Bool = { try await ytm.isMoving($0) }) {
        self.playlist = playlist
        self.isMoving = isMoving
    }

    nonisolated static func height(for width: CGFloat) -> CGFloat { (width * 9 / 16).rounded() }

    /// Room is kept for it while it isn't known yet, so nothing jumps when it is.
    func mayShow(_ song: QueueItem?) -> Bool {
        guard let song else { return false }
        return found?.song == song.id ? isAvailable ?? song.mayHaveVideo : song.mayHaveVideo
    }

    func need(_ sound: Player, isSeen: Bool, isWanted: Bool) -> Need {
        Need(song: sound.current?.id, stream: sound.stream?.hlsURL,
             isResolving: sound.isPlaying && sound.stream == nil, isSeen: isSeen, isWanted: isWanted, tries: tries)
    }

    func tryAgain() { tries += 1 }

    /// Finds out whether what plays has a video and, if it's wanted, shows it in time with the sound until cancelled.
    /// Every wait may be the last: a later run has taken over by then, and what's here is that one's.
    func run(with sound: Player, isSeen: Bool, isWanted: Bool) async {
        let need = need(sound, isSeen: true, isWanted: isWanted)
        if state == .showing, shown == need {
            guard !isSeen else { return await follow(sound) }
            // Another window passing over, or a swipe to the next Space and back: it goes on.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
        }
        if let own {
            let old = ClearedDeck(player: own, ticker: nil, failure: nil)
            DispatchQueue.global(qos: .utility).async { old.empty() }   // may wait for a download: Player.clear
        }
        (own, player, state) = (nil, nil, .off)
        guard isSeen else { return }
        guard let song = sound.current else {
            (isAvailable, isWide) = (false, false)
            return
        }
        if found?.song != song.id { (found, isAvailable) = (nil, nil) }
        // Whatever plays is looked at, whatever it's called; one that's likely only a song, without a word.
        let isLikely = mayShow(song)
        if !isLikely { isWide = false }
        if isWanted, isLikely { state = .loading }
        // It's on its way, and says where the video is. A song's can wait until it plays.
        if sound.stream == nil, sound.isPlaying || !isLikely { return }
        do {
            guard let url = try await video(of: song, sound), isWanted else {
                if !Task.isCancelled { (state, isWide) = (.off, false) }
                return
            }
            try Task.checkCancellation()
            shown = need
            if sound.stream?.isHLS == true {
                (player, state, isWide) = (sound.sounding, .showing, true)
            } else {
                try await show(url, with: sound)
            }
        } catch {
            guard !Task.isCancelled else { return }
            devLog("video: \(error.localizedDescription)")
            (state, isWide) = (isWanted && mayShow(song) ? .failed : .off, false)
        }
    }

    private func video(of song: QueueItem, _ sound: Player) async throws -> URL? {
        if let found, found.tries == tries { return found.url }
        var url = tries == 0 ? sound.stream?.hlsURL : nil   // the one there was may be what failed
        if url == nil { url = try await playlist(song.videoID) }
        if let there = url, try await !isMoving(there) { url = nil }
        try Task.checkCancellation()
        (found, isAvailable) = (Found(song: song.id, url: url, tries: tries), url != nil)
        return url
    }

    // MARK: - In time with the sound

    private func show(_ url: URL, with sound: Player) async throws {
        #if arch(arm64)
        _ = Self.playsVP9
        #endif
        let asked = Date.now, item = AVPlayerItem(url: url), picture = AVPlayer(playerItem: item)
        item.preferredMaximumResolution = resolution
        picture.isMuted = true
        picture.allowsExternalPlayback = false   // AirPlay has the sound, not this
        picture.automaticallyWaitsToMinimizeStalling = false   // it starts when it's told to
        (own, player) = (picture, picture)
        for _ in 0..<300 where item.status == .unknown { try await Task.sleep(for: .milliseconds(50)) }
        guard item.status == .readyToPlay else { throw item.error ?? URLError(.timedOut) }
        // Without its own sound: starting that held the picture back, 0.1 s at 1.5×.
        if let sounds = try await item.asset.loadMediaSelectionGroup(for: .audible) { item.select(nil, in: sounds) }
        await start(picture, with: sound)
        try Task.checkCancellation()
        (state, isWide) = (.showing, true)
        devLog(String(format: "video: shown after %.2fs", Date.now.timeIntervalSince(asked)))
        await follow(sound)
    }

    private func follow(_ sound: Player) async {
        guard let own else { return }   // a deck's own picture has no other sound to follow
        await observeChanges { (sound.isPlaying, sound.position) } _: { _ in await keep(own, with: sound) }
    }

    /// Looks, ten times a second and after each seek, whether the picture is where the sound is.
    private func keep(_ picture: AVPlayer, with sound: Player) async {
        guard own === picture, !Task.isCancelled else { return }
        if let error = picture.currentItem?.error {
            devLog("video: \(error.localizedDescription)")
            (state, isWide) = (.failed, false)
            return
        }
        let deck = sound.sounding
        guard sound.isPlaying else {
            picture.pause()
            // The playhead, not the deck's clock: a seek that's still landing has moved only that.
            if abs(picture.currentTime().seconds - sound.position) > 0.25 { await start(picture, with: sound) }
            return
        }
        guard let clock = deck.currentItem?.timebase, clock.rate != 0 else { return picture.pause() }   // it's loading
        let off = abs(picture.currentTime().seconds - deck.currentTime().seconds)
        // Its last moment may be shorter than the sound's.
        if picture.rate != deck.rate || off > 0.08, sound.duration - sound.position > 1 {
            await start(picture, with: sound)
        }
    }

    /// Puts the picture where the sound is, and sets it going on the sound's clock if that's running. It waits on its
    /// last frame meanwhile, a third of a second. Where that can't be done, `keep` tries again in a tenth of one.
    private func start(_ picture: AVPlayer, with sound: Player) async {
        picture.pause()
        let asked = Date.now, speed = sound.isPlaying ? sound.sounding.rate : 0, to = place(of: sound)
        let watch = Task { await giveUpLoading(picture, onceMoved: sound) }
        defer { watch.cancel() }
        if speed == 0 || abs(picture.currentTime().seconds - to) > 0.3 || !has(picture, to) {
            await picture.seek(to: CMTime(seconds: to + lead * Double(speed), preferredTimescale: 600),
                               toleranceBefore: .zero, toleranceAfter: .zero)
        }
        guard speed != 0, own === picture, picture.status == .readyToPlay else { return }
        _ = await picture.preroll(atRate: speed)
        guard own === picture, let clock = sound.sounding.currentItem?.timebase, clock.rate != 0 else { return }
        // Set going where it has nothing, it fetches all there is on the way before it shows any of it.
        guard has(picture, place(of: sound)) else {
            lead = min(5, Date.now.timeIntervalSince(asked) + 0.5)
            return
        }
        lead = 0.5
        let soon = CMTimeAdd(CMClock.hostTimeClock.time, CMTime(value: 1, timescale: 20))
        picture.setRate(Float(clock.rate), time: CMClock.hostTimeClock.convertTime(soon, to: clock), atHostTime: soon)
    }

    /// The playhead while paused, not the deck's clock: a seek that's still landing has moved only that.
    private func place(of sound: Player) -> Double {
        sound.isPlaying ? sound.sounding.currentTime().seconds : sound.position
    }

    /// Whether what the picture has loaded reaches where the sound is, or starts so soon after that it can wait there.
    private func has(_ picture: AVPlayer, _ place: Double) -> Bool {
        let ahead = picture.currentTime().seconds - place
        if ahead > 0 { return ahead <= lead * 2 + 0.1 }   // at up to twice the speed
        return picture.currentItem?.loadedTimeRanges.contains {
            $0.timeRangeValue.containsTime(CMTime(seconds: place + 0.1, preferredTimescale: 600))
        } == true
    }

    /// The sound went elsewhere, to another chapter say, before the picture had loaded: what's coming is for nothing.
    private func giveUpLoading(_ picture: AVPlayer, onceMoved sound: Player) async {
        var last = place(of: sound)
        while true {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            let now = place(of: sound)
            if abs(now - last) > 1 {
                picture.currentItem?.cancelPendingSeeks()
                return picture.cancelPendingPrerolls()
            }
            last = now
        }
    }

    private var resolution: CGSize {
        let height = Self.sharpness(for: pixels.height)
        return CGSize(width: (height * 16 / 9).rounded(.up), height: height)
    }

    /// YouTube's step for a picture so many pixels high. Up to 1080p, one of twice that: its small ones are squeezed so
    /// hard (0.8 Mbps at 360p) that they look soft at their own size.
    /// ponytail: 1440p at most. Its 4K takes twice the data (19 Mbps), which only a full-screen Retina display shows.
    nonisolated static func sharpness(for pixels: CGFloat) -> CGFloat {
        let least = max(min(pixels * 2, 1080), pixels) * 0.9
        return [360, 480, 720, 1080].first { $0 >= least } ?? 1440
    }

    #if arch(arm64)
    /// YouTube has more than 1080p as VP9 only, which macOS plays once it's asked to. Not on Intel, where that may be
    /// the processor's work.
    private static let playsVP9: Void = VTRegisterSupplementalVideoDecoderIfAvailable(kCMVideoCodecType_VP9)
    #endif
}
