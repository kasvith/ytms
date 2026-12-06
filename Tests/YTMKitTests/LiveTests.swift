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

    /// AVFoundation itself says it can play the URL; the length it reads, in seconds.
    func playableDuration(_ url: URL) async throws -> Double {
        let (playable, duration) = try await AVURLAsset(url: url).load(.isPlayable, .duration)
        print("AVURLAsset \(url.host() ?? ""): isPlayable=\(playable) duration=\(duration.seconds)")
        #expect(playable)
        return duration.seconds
    }
}
