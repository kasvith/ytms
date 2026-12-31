import Foundation

/// A video's picture: its HLS playlist, H.264 up to 1080p, which AVPlayer plays as it is. The answer that brings the
/// sound brings this too (`ResolvedStream.hlsURL`).
extension YTMClient {
    /// The playlist by itself, where the sound came without one: a downloaded episode, say. Nil if there's none, or
    /// YouTube won't give it to someone who isn't signed in.
    public func videoPlaylist(videoID: String) async throws -> URL? {
        do {
            return Self.hlsURL(try await player(videoID, as: .visionOS, visitorData: await anonymousVisitorData()))
        } catch YTMError.loginRequired, YTMError.ageRestricted, YTMError.premiumOnly, YTMError.unplayable {
            return nil
        }
    }

    /// The sizes there are to watch, sharpest first. None where there's nothing to: many podcasts' and songs' "video"
    /// is one still picture.
    public func videoSizes(_ playlist: URL) async throws -> [VideoSize] {
        let (data, response) = try await session.data(from: playlist)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let text = String(bytes: data, encoding: .utf8) else { throw URLError(.cannotDecodeContentData) }
        return Self.isMoving(text) ? Self.sizes(text) : []
    }

    /// By the bits its sharpest H.264 picture takes, its sound's ~130 kbps among them. Of ten uploads looked at (Dec
    /// 2026), stills took 278–333 kbps at 1080p and videos 3,374 or more; at 360p, 237 against 513.
    static func isMoving(_ playlist: String) -> Bool {
        let pictures = variants(playlist).filter { $0.codecs.contains("avc1") }
            .map { (pixels: $0.size.width * $0.size.height, bits: $0.bits) }
        guard let sharpest = pictures.max(by: { $0 < $1 }) else { return false }
        return sharpest.bits > 230_000 + sharpest.pixels / 2
    }

    /// One of each: most come as H.264 and as VP9, which is all there is above 1080p, and which only plays on Apple
    /// silicon (`VideoPicture.playsVP9`).
    static func sizes(_ playlist: String, vp9: Bool = playsVP9) -> [VideoSize] {
        var seen = Set<Int>()
        return variants(playlist).filter { $0.codecs.contains("avc1") || vp9 && $0.codecs.contains("vp09") }
            .map(\.size).sorted { $0.lines > $1.lines }.filter { seen.insert($0.lines).inserted }
    }

    #if arch(arm64)
    static let playsVP9 = true
    #else
    static let playsVP9 = false
    #endif

    private struct Variant {
        let size: VideoSize
        let bits: Int
        let codecs: Substring
    }

    private static func variants(_ playlist: String) -> [Variant] {
        playlist.split(whereSeparator: \.isNewline).compactMap { line in
            guard line.hasPrefix("#EXT-X-STREAM-INF"),
                  let codecs = line.firstMatch(of: /CODECS="([^"]*)"/)?.1,
                  let bits = line.firstMatch(of: /[:,]BANDWIDTH=(\d+)/).flatMap({ Int($0.1) }),
                  let size = line.firstMatch(of: /RESOLUTION=(\d+)x(\d+)/),
                  let width = Int(size.1), let height = Int(size.2) else { return nil }
            return Variant(size: VideoSize(width: width, height: height), bits: bits, codecs: codecs)
        }
    }
}

/// A size a video comes in, in pixels.
public struct VideoSize: Hashable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) { (self.width, self.height) = (width, height) }

    /// What YouTube calls it, 1080 for 1080p: by the 16:9 picture it fits in, one that stands upright laid on its side.
    public var lines: Int {
        let lines = max(min(width, height), max(width, height) * 9 / 16)
        return [144, 240, 360, 480, 720, 1080, 1440, 2160, 4320].min { abs($0 - lines) < abs($1 - lines) } ?? lines
    }
}
