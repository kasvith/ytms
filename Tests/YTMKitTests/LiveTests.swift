import AVFoundation
import Foundation
import Testing
@testable import YTMKit

/// Against the real YouTube Music, anonymously: `YTMS_LIVE=1 swift test`. About ten requests
/// in all. Locale en/US and GMT, so nothing about this machine goes out but its address.
let isLive = ProcessInfo.processInfo.environment["YTMS_LIVE"] == "1"
let live = YTMClient(timeZone: .gmt)
/// Queen – Bohemian Rhapsody, the song (not the video).
let liveSong = "BSTsnWoslP4"

@Suite(.serialized, .enabled(if: isLive, "set YTMS_LIVE=1 to run against YouTube Music"))
struct Live {
    @Test func homeAndSearch() async throws {
        let home = try await live.home()
        #expect(!home.chips.isEmpty)
        #expect(home.shelves.contains { !$0.items.isEmpty })

        let all = try await live.search("bohemian rhapsody queen")
        #expect(all.topResult != nil)
        #expect(!all.sections.flatMap(\.items).isEmpty)

        let songs = try await live.search("bohemian rhapsody queen", filter: .songs)
        let tracks = songs.sections.flatMap(\.items).compactMap { if case .track(let t) = $0 { t } else { nil } }
        #expect(tracks.contains { $0.videoID == liveSong })
        let token = try #require(songs.continuation)
        let more = try await live.search(continuation: token)
        #expect(!(more.sections.first?.items.isEmpty ?? true))

        let suggested = try await live.searchSuggestions("queen")
        #expect(!suggested.queries.isEmpty)
        #expect(suggested.hits.contains { if case .artist(let a) = $0 { a.name == "Queen" } else { false } })
    }

    @Test func streamPlays() async throws {
        let stream = try await live.stream(videoID: liveSong)
        print("live stream: isHLS=\(stream.isHLS) mime=\(stream.mimeType) bitrate=\(stream.bitrate ?? 0) "
            + "bytes=\(stream.contentLength ?? 0) duration=\(stream.duration ?? 0) loudness=\(stream.loudnessDb ?? 0) "
            + "expires=\(stream.expiresAt.map(String.init(describing:)) ?? "-") "
            + "cutOff=\(await live.cutOff)")
        #expect(stream.expiresAt.map { $0 > .now } == true)

        if !stream.isHLS {
            var request = URLRequest(url: stream.url)
            request.setValue("bytes=0-1023", forHTTPHeaderField: "Range")
            let (data, response) = try await URLSession.shared.data(for: request)
            let http = try #require(response as? HTTPURLResponse)
            #expect(http.statusCode == 206)
            #expect(http.value(forHTTPHeaderField: "Content-Type") == "audio/mp4")
            #expect(data.count == 1024)
        }

        #expect(abs((stream.duration ?? 0) - 354) < 1)
        let reported = try await playableDuration(stream.url)
        if stream.isHLS {
            #expect(abs(reported - 354) < 2)
        } else {
            // Known quirk: YouTube's fragmented MP4 also states the full length in its `moov`, and
            // AVFoundation adds the fragments on top, so it reports twice the length and plays on
            // past the end without finishing. The player ends items at `stream.duration`
            // (`forwardPlaybackEndTime`). If this starts failing, the quirk is gone.
            #expect(abs(reported - 2 * 354) < 2)
        }
        if let hls = stream.hlsURL, hls != stream.url {
            #expect(abs(try await playableDuration(hls) - 354) < 2)
        }
    }

    /// iOS Producer (for "Made for Kids" songs) still answers with a plain itag 140 file.
    @Test func iosProducerProfile() async throws {
        let visitor = await live.webConfig().visitorData
        let player = try await live.player(liveSong, as: .iosProducer, visitorData: visitor)
        #expect(YTMClient.fileStream(player) != nil)
    }

    /// The Premium path's machinery, anonymously: the current player prepared by EJS, and a
    /// real web `/player` answer's `n` and `sig` solved. Unsolved, googlevideo refuses the URL
    /// outright. Solved, it plays, but anonymously (no PO token) only its first ~1 MiB; the
    /// end answers 403, which is how `resolveStream` tells a session without Premium.
    @Test func webChallenges() async throws {
        let player = try await live.webPlayer(liveSong)
        let format = try #require(YTMClient.audioFormat(player, itag: 140))
        let link = try #require(ChallengedURL(format: format))
        #expect(link.n != nil)
        let answers = try await live.solver.solve(n: link.n.map { [$0] } ?? [], sig: link.sig.map { [$0] } ?? [])
        let solved = try #require(link.solved(answers))
        let unsolved = try #require(link.url.url)
        let length = try #require(format["contentLength"].string.flatMap { Int($0) })

        func status(_ url: URL, at offset: Int) async throws -> Int {
            var request = URLRequest(url: url)
            request.setValue("bytes=\(offset)-\(offset + 1023)", forHTTPHeaderField: "Range")
            let (_, response) = try await URLSession.shared.data(for: request)
            return try #require(response as? HTTPURLResponse).statusCode
        }
        let unsolvedStart = try await status(unsolved, at: 0)
        let solvedStart = try await status(solved, at: 0)
        let solvedMiB = try await status(solved, at: 1 << 20)
        let solvedEnd = try await status(solved, at: length - 1024)
        print("web itag 140: unsolved@0=\(unsolvedStart) solved@0=\(solvedStart) solved@1MiB=\(solvedMiB) "
            + "solved@end=\(solvedEnd) sig=\(link.sig != nil)")
        #expect(unsolvedStart == 403)
        #expect(solvedStart == 206)
        // (So AVFoundation can't open it anonymously either: it reads past the cut-off.)
        #expect(solvedEnd == 403, "anonymous web files now play to the end: the Premium probe needs another look")
    }

    /// AVFoundation itself says it can play the URL; the length it reads, in seconds.
    func playableDuration(_ url: URL) async throws -> Double {
        let (playable, duration) = try await AVURLAsset(url: url).load(.isPlayable, .duration)
        print("AVURLAsset \(url.host() ?? ""): isPlayable=\(playable) duration=\(duration.seconds)")
        #expect(playable)
        return duration.seconds
    }
}

/// Signed in, against the real account: `YTMS_LIVE_AUTH=1 YTMS_COOKIES='<Cookie header>' swift test`.
/// The cookies stay in this process: nothing here writes them anywhere. Rotation (which gives
/// this copy new cookies the app's copy won't have) runs only with `YTMS_LIVE_ROTATE=1` too.
let liveCookies = ProcessInfo.processInfo.environment["YTMS_COOKIES"] ?? ""
let isLiveAuth = ProcessInfo.processInfo.environment["YTMS_LIVE_AUTH"] == "1" && !liveCookies.isEmpty

@Suite(.serialized, .enabled(if: isLiveAuth, "set YTMS_LIVE_AUTH=1 and YTMS_COOKIES to run signed in"))
struct LiveAuth {
    let session = YouTubeSession(cookies: liveCookies) { _ in }

    @Test func accountAndLikes() async throws {
        let client = YTMClient(timeZone: .gmt, auth: session)
        let account = try await client.account()
        #expect(!account.name.isEmpty)
        #expect(account.isPremium != nil)
        print("signed in: premium=\(account.isPremium.map(String.init) ?? "unknown") "
            + "handle=\(account.handle != nil) photo=\(account.photo != nil)")
        let liked = try await client.likedSongs()
        print("liked songs: \(liked.count)")
        #expect(liked.allSatisfy { !$0.videoID.isEmpty })
        // A signed-in visitor ID, from the page read with the session's cookies.
        #expect(!(await client.webConfig().visitorData.isEmpty))
    }

    /// Premium: the web path's itag 141, playable to its end. Otherwise the app clients' file.
    @Test func premiumStream() async throws {
        let client = YTMClient(timeZone: .gmt, auth: session)
        let premium = try await client.account().isPremium
        let stream = try await client.stream(videoID: liveSong)
        let query = URLComponents(url: stream.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let itag = query.first { $0.name == "itag" }?.value
        let c = query.first { $0.name == "c" }?.value
        print("signed-in stream: premium=\(premium.map(String.init) ?? "unknown") itag=\(itag ?? "-") c=\(c ?? "-") "
            + "cutOff=\(await client.cutOff)")
        if premium == true {
            #expect(itag == "141" && c == "WEB_REMIX")
            let length = try #require(stream.contentLength)
            var request = URLRequest(url: stream.url)
            request.setValue("bytes=\(length - 1024)-\(length - 1)", forHTTPHeaderField: "Range")
            let (_, response) = try await URLSession.shared.data(for: request)
            #expect(try #require(response as? HTTPURLResponse).statusCode == 206)
            let (playable, duration) = try await AVURLAsset(url: stream.url).load(.isPlayable, .duration)
            print("AVURLAsset itag 141: isPlayable=\(playable) duration=\(duration.seconds)")
            #expect(playable)
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YTMS_LIVE_ROTATE"] == "1"))
    func rotation() async throws {
        let before = await session.cookieHeader
        try await session.rotateCookies()
        #expect(await session.cookieHeader != before)
    }
}
