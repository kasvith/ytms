import Testing
@testable import YTMKit

/// What the playlists of real uploads say of their pictures (30 Dec 2026), their addresses taken out.
struct VideoTests {
    @Test(arguments: [
        ("a song's cover", [(155_631, 240, 240), (190_717, 720, 720), (278_290, 1080, 1080)], false),
        ("a podcast's cover", [(208_665, 426, 240), (277_476, 1280, 720), (333_341, 1920, 1080)], false),
        ("a cover, small only", [(208_665, 426, 240)], false),
        ("a filmed podcast", [(332_283, 426, 240), (1_195_485, 1280, 720), (4_680_275, 1920, 1080)], true),
        ("a filmed podcast, small only", [(332_283, 426, 240)], true),
        ("a music video", [(807_605, 640, 360)], true)
    ])
    func stillOrMoving(_ name: String, _ pictures: [(bits: Int, width: Int, height: Int)], _ moves: Bool) {
        let playlist = "#EXTM3U\n" + pictures.map {
            """
            #EXT-X-STREAM-INF:BANDWIDTH=\($0.bits),CODECS="avc1.4D401F,mp4a.40.2",RESOLUTION=\($0.width)x\($0.height),FRAME-RATE=30
            https://example.invalid/\($0.height)
            """
        }.joined(separator: "\n")
        #expect(YTMClient.isMoving(playlist) == moves, "\(name)")
    }

    @Test func nothingToWatch() {
        #expect(!YTMClient.isMoving(""))
        #expect(!YTMClient.isMoving("#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=130000,CODECS=\"mp4a.40.2\"\nhttps://example.invalid/a"))
        // A variant's average isn't its bandwidth.
        #expect(!YTMClient.isMoving("#EXT-X-STREAM-INF:AVERAGE-BANDWIDTH=9000000,BANDWIDTH=300000,CODECS=\"avc1\",RESOLUTION=1920x1080"))
    }
}
