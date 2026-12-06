import Foundation
import Testing
@testable import YTMKit

struct SegmentsTests {
    /// A version-0 `sidx`: timescale 44100, two subsegments (1000 bytes / 10 s, 2000 bytes / 5 s).
    static let sidx: Data = {
        func be(_ value: UInt64, _ count: Int) -> [UInt8] { (0..<count).reversed().map { UInt8(value >> (8 * $0) & 0xff) } }
        var body: [UInt8] = [0, 0, 0, 0] + be(1, 4) + be(44100, 4) + be(0, 4) + be(0, 4) + be(0, 2) + be(2, 2)
        body += be(1000, 4) + be(441_000, 4) + be(0x9000_0000, 4)
        body += be(2000, 4) + be(220_500, 4) + be(0x9000_0000, 4)
        return Data(be(UInt64(8 + body.count), 4) + Array("sidx".utf8) + body)
    }()

    @Test func readsSubsegmentsFromTheIndex() throws {
        // The box ends at byte 1222, so the first subsegment starts at 1223.
        let segments = try #require(YTMClient.segments(sidx: Self.sidx, endingAt: 1222))
        #expect(segments == [.init(offset: 1223, size: 1000, duration: 10), .init(offset: 2223, size: 2000, duration: 5)])

        let url = URL(string: "https://example.com/videoplayback?itag=140")!
        let playlist = YTMClient.playlist(url: url, initRange: 0...758, segments: segments)
        #expect(playlist.contains(#"#EXT-X-MAP:URI="https://example.com/videoplayback?itag=140",BYTERANGE="759@0""#))
        #expect(playlist.contains("#EXTINF:5.000,\n#EXT-X-BYTERANGE:2000@2223\nhttps://example.com/videoplayback?itag=140"))
        #expect(playlist.hasSuffix("#EXT-X-ENDLIST\n"))
    }

    @Test func refusesWhatIsNotAnIndex() {
        #expect(YTMClient.segments(sidx: Data(repeating: 0, count: 64), endingAt: 63) == nil)
        #expect(YTMClient.segments(sidx: Self.sidx.prefix(40), endingAt: 39) == nil)   // cut short
    }
}
