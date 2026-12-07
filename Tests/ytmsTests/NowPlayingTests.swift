import CoreGraphics
import MediaPlayer
import Testing
@testable import ytms

struct NowPlayingTests {
    /// MediaPlayer asks for the cover off the main thread; a handler isolated to the main actor traps there.
    @MainActor @Test func artworkGivesItsImageOffTheMainThread() async throws {
        let context = try #require(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        nonisolated(unsafe) let artwork = Player.nowPlayingArtwork(image)
        #expect(artwork.bounds.size == CGSize(width: 4, height: 4))
        let size = await Task.detached { artwork.image(at: CGSize(width: 2, height: 2))?.size }.value
        #expect(size == CGSize(width: 4, height: 4))
    }
}
