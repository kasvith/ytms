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

    /// A music video's, both codecs of each size and two of the sounds.
    @Test func sizesToPickFrom() {
        let playlist = [
            ("426x240", "avc1.4D4015,mp4a.40.2"), ("426x240", "avc1.4D4015,mp4a.40.5"), ("640x360", "vp09.00.21.08,mp4a.40.2"),
            ("640x360", "avc1.4D401E,mp4a.40.2"), ("1920x1080", "avc1.640028,mp4a.40.2"), ("1920x1080", "vp09.00.40.08,mp4a.40.2"),
            ("2560x1440", "vp09.00.50.08,mp4a.40.2"), ("3840x2160", "vp09.00.50.08,mp4a.40.2"), ("7680x4320", "av01.0.17M.08")
        ].map { "#EXT-X-STREAM-INF:BANDWIDTH=9000000,CODECS=\"\($1)\",RESOLUTION=\($0),FRAME-RATE=24\nhttps://example.invalid/a" }
            .joined(separator: "\n")
        #expect(YTMClient.sizes(playlist, vp9: true).map(\.lines) == [2160, 1440, 1080, 360, 240])
        #expect(YTMClient.sizes(playlist, vp9: false).map(\.lines) == [1080, 360, 240], "an Intel Mac plays H.264 only")
    }

    @Test(arguments: [(1920, 1080, 1080), (854, 480, 480), (426, 240, 240), (1080, 1080, 1080), (1920, 804, 1080),
                      (1440, 1080, 1080), (1080, 1920, 1080), (4096, 2160, 2160)])
    func calledAsYouTubeDoes(_ width: Int, _ height: Int, _ lines: Int) {
        #expect(VideoSize(width: width, height: height).lines == lines)
    }

    @Test func nothingToWatch() {
        #expect(!YTMClient.isMoving("") && YTMClient.sizes("").isEmpty)
        #expect(!YTMClient.isMoving("#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=130000,CODECS=\"mp4a.40.2\"\nhttps://example.invalid/a"))
        // A variant's average isn't its bandwidth.
        #expect(!YTMClient.isMoving("#EXT-X-STREAM-INF:AVERAGE-BANDWIDTH=9000000,BANDWIDTH=300000,CODECS=\"avc1\",RESOLUTION=1920x1080"))
    }
}
