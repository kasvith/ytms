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
    /// The one choice of how sharp, for everything too: 1080 for 1080p, 0 for Auto.
    static let qualityKey = "videoQuality"

    enum State { case off, loading, showing, failed }

    /// What `run` goes by. When any of it changes, it's run again.
    struct Need: Hashable {
        let song: UUID?
        let stream: URL?
        let isResolving: Bool
        let isSeen: Bool
        let isWanted: Bool
        let tries: Int
        let softenings: Int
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
    /// The sizes this one has, sharpest first.
    private(set) var sizes: [VideoSize] = []
    /// It's being watched, and there are sizes to pick from.
    var hasSizes: Bool { state != .off && !sizes.isEmpty }
    /// The size it's showing in, as YouTube calls it.
    private(set) var lines: Int?
    private var tries = 0
    /// How often a softer picture was picked than the one showing.
    private var softenings = 0
    /// How many pixels it's shown in: how sharp a picture Auto fetches goes by that.
    @ObservationIgnored var pixels = CGSize.zero {
        didSet { if pixels != oldValue { fit() } }
    }
    /// What's picked (`qualityKey`). A sharper picture takes over by itself within two seconds. A softer one wouldn't
    /// for minutes, all that's loaded of the sharp one: that's let go of, and it's loaded anew.
    @ObservationIgnored var quality = 0 {
        didSet {
            guard quality != oldValue else { return }
            fit()
            if own != nil, let lines, lines > VideoSize(limit).lines { softenings += 1 }
        }
    }
    @ObservationIgnored private var own: AVPlayer?
    /// How long before the sound gets there the picture is put somewhere, in seconds: longer once that wasn't enough.
    @ObservationIgnored private var lead = 0.5
    /// What it was showing for.
    @ObservationIgnored private var shown: Need?
    @ObservationIgnored private var found: Found?
    @ObservationIgnored private let playlist: @Sendable (String) async throws -> URL?
    @ObservationIgnored private let sizesIn: @Sendable (URL) async throws -> [VideoSize]

    init(playlist: @escaping @Sendable (String) async throws -> URL? = { try await ytm.videoPlaylist(videoID: $0) },
         sizes: @escaping @Sendable (URL) async throws -> [VideoSize] = { try await ytm.videoSizes($0) }) {
        self.playlist = playlist
        sizesIn = sizes
    }

    nonisolated static func height(for width: CGFloat) -> CGFloat { (width * 9 / 16).rounded() }

    /// Room is kept for it while it isn't known yet, so nothing jumps when it is.
    func mayShow(_ song: QueueItem?) -> Bool {
        guard let song else { return false }
        return found?.song == song.id ? isAvailable ?? song.mayHaveVideo : song.mayHaveVideo
    }

    func need(_ sound: Player, isSeen: Bool, isWanted: Bool) -> Need {
        Need(song: sound.current?.id, stream: sound.stream?.hlsURL,
             isResolving: sound.isPlaying && sound.stream == nil, isSeen: isSeen, isWanted: isWanted, tries: tries,
             softenings: softenings)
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
        (own, player, state, lines) = (nil, nil, .off, nil)
        guard isSeen else { return }
        guard let song = sound.current else {
            (isAvailable, isWide) = (false, false)
            return
        }
        if found?.song != song.id { (found, isAvailable, sizes) = (nil, nil, []) }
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
                fit()
                await follow(sound)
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
        var sizes: [VideoSize] = []
        if let there = url { sizes = try await sizesIn(there) }
        if sizes.isEmpty { url = nil }
        try Task.checkCancellation()
        // Above 1080p there's only VP9, and a deck may have loaded its live stream before that was asked for.
        if sound.stream?.isHLS == true { sizes.removeAll { $0.lines > 1080 } }
        (found, isAvailable, self.sizes) = (Found(song: song.id, url: url, tries: tries), url != nil, sizes)
        return url
    }

    // MARK: - In time with the sound

    private func show(_ url: URL, with sound: Player) async throws {
        #if arch(arm64)
        _ = Self.playsVP9
        #endif
        let asked = Date.now, item = AVPlayerItem(url: url), picture = AVPlayer(playerItem: item)
        picture.isMuted = true
        picture.allowsExternalPlayback = false   // AirPlay has the sound, not this
        picture.automaticallyWaitsToMinimizeStalling = false   // it starts when it's told to
        (own, player) = (picture, picture)
        fit()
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
        await observeChanges { (sound.isPlaying, sound.position) } _: { _ in
            let size = player?.currentItem?.presentationSize ?? .zero
            let now = size == .zero ? nil : VideoSize(size).lines
            if lines != now { lines = now }
            if let own { await keep(own, with: sound) }   // a deck's own picture has no other sound to follow
        }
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

    // MARK: - How sharp

    /// The size that's picked or, where this video hasn't that one, its next one down. Nil for Auto.
    func size(picked quality: Int) -> VideoSize? {
        quality == 0 ? nil : sizes.first { $0.lines <= quality } ?? sizes.last
    }

    /// The sharpest to fetch. AVPlayer takes less where the connection can't carry it, so the picture doesn't stop.
    private var limit: CGSize {
        if let picked = size(picked: quality) { return CGSize(width: picked.width, height: picked.height) }
        let height = own == nil ? 1080 : Self.sharpness(for: pixels.height)   // a live stream's: Player.load
        return CGSize(width: (height * 16 / 9).rounded(.up), height: height)
    }

    private func fit() { player?.currentItem?.preferredMaximumResolution = limit }

    /// YouTube's step for a picture so many pixels high. Up to 1080p, one of twice that: its small ones are squeezed so
    /// hard (0.8 Mbps at 360p) that they look soft at their own size.
    nonisolated static func sharpness(for pixels: CGFloat) -> CGFloat {
        let least = max(min(pixels * 2, 1080), pixels) * 0.9
        return [360, 480, 720, 1080, 1440].first { $0 >= least } ?? 2160
    }

    #if arch(arm64)
    /// YouTube has more than 1080p as VP9 only, which macOS plays once it's asked to. Not on Intel, where that may be
    /// the processor's work.
    private static let playsVP9: Void = VTRegisterSupplementalVideoDecoderIfAvailable(kCMVideoCodecType_VP9)
    #endif
}

private extension VideoSize {
    init(_ size: CGSize) { self.init(width: Int(size.width), height: Int(size.height)) }
}
