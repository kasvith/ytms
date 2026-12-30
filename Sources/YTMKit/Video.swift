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

    /// Whether there's anything to watch: many podcasts' and songs' "video" is one still picture.
    public func isMoving(_ playlist: URL) async throws -> Bool {
        let (data, response) = try await session.data(from: playlist)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let text = String(bytes: data, encoding: .utf8) else { throw URLError(.cannotDecodeContentData) }
        return Self.isMoving(text)
    }

    /// By the bits its sharpest H.264 picture takes, its sound's ~130 kbps among them. Of ten uploads looked at (Dec
    /// 2026), stills took 278–333 kbps at 1080p and videos 3,374 or more; at 360p, 237 against 513.
    static func isMoving(_ playlist: String) -> Bool {
        let pictures = playlist.split(whereSeparator: \.isNewline).compactMap { line -> (pixels: Int, bits: Int)? in
            guard line.hasPrefix("#EXT-X-STREAM-INF"), line.contains("avc1"),
                  let bits = line.firstMatch(of: /[:,]BANDWIDTH=(\d+)/).flatMap({ Int($0.1) }),
                  let size = line.firstMatch(of: /RESOLUTION=(\d+)x(\d+)/),
                  let width = Int(size.1), let height = Int(size.2) else { return nil }
            return (width * height, bits)
        }
        guard let sharpest = pictures.max(by: { $0 < $1 }) else { return false }
        return sharpest.bits > 230_000 + sharpest.pixels / 2
    }
}
