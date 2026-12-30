import Foundation
import Network
@testable import ytms

/// Ten minutes of grey over HTTP from this Mac, each four seconds of it 0.3 s in coming, as from far away. YouTube's
/// videos come so too: a list of pieces (HLS), each fetched when it's needed.
@MainActor final class SlowFilm {
    nonisolated static let seconds = 600.0
    private static let piece = 4
    /// The pieces asked for so far, by where they start.
    private(set) var asked: [Int] = []
    private let listener: NWListener

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                connection.start(queue: .main)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, _, _ in
                    MainActor.assumeIsolated { self?.answer(connection, String(decoding: data ?? Data(), as: UTF8.self)) }
                }
            }
        }
        listener.start(queue: .main)
    }

    deinit { listener.cancel() }

    /// Nil until it listens.
    var url: URL? { (listener.port?.rawValue).flatMap { $0 == 0 ? nil : URL(string: "http://127.0.0.1:\($0)/film.m3u8") } }

    private func answer(_ connection: NWConnection, _ request: String) {
        let name = request.split(separator: " ").dropFirst().first?.dropFirst() ?? ""
        let body: Data, type: String
        if name == "film.m3u8" {
            let pieces = stride(from: 0, to: Int(Self.seconds), by: Self.piece).map { "#EXTINF:\(Self.piece),\n\($0).m4s\n" }
            (body, type) = (Data(("#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-TARGETDURATION:\(Self.piece)\n"
                                + "#EXT-X-MAP:URI=\"start.mp4\"\n" + pieces.joined() + "#EXT-X-ENDLIST\n").utf8),
                            "application/vnd.apple.mpegurl")
        } else if let start = Int(name.prefix { $0 != "." }) {
            asked.append(start)
            (body, type) = (Self.pictures(from: start), "video/mp4")
        } else {
            (body, type) = (Self.start, "video/mp4")
        }
        let head = "HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        DispatchQueue.main.asyncAfter(deadline: .now() + (name.hasSuffix(".m4s") ? 0.3 : 0)) {
            connection.send(content: Data(head.utf8) + body, isComplete: true,
                            completion: .contentProcessed { _ in connection.cancel() })
        }
    }

    /// The same four seconds each time, but for when they are (`tfdt`).
    private static func pictures(from start: Int) -> Data {
        var data = grey
        guard let when = data.firstRange(of: Data("tfdt".utf8))?.upperBound else { return data }
        let time = withUnsafeBytes(of: UInt64(start * timescale).bigEndian) { Data($0) }
        data.replaceSubrange(when + 4..<when + 12, with: time)
        return data
    }

    // ffmpeg -f lavfi -i color=c=gray:s=64x36:r=4:d=4 -c:v libx264 -g 16 -f hls -hls_segment_type fmp4
    private static let timescale = 16384
    private static let start = Data(base64Encoded: """
        AAAAHGZ0eXBpc281AAACAGlzbzVpc282bXA0MQAAAwxtb292AAAAbG12aGQAAAAAAAAAAAAAAAAAAAPoAAAAAAABAAABAAAAAAAAAAAAAAAA\
        AQAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAAACD3RyYWsAAABcdGtoZAAA\
        AAMAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAEAAAAAAQAAAACQA\
        AAAAACRlZHRzAAAAHGVsc3QAAAAAAAAAAQAAAAAAAAAAAAEAAAAAAYdtZGlhAAAAIG1kaGQAAAAAAAAAAAAAAAAAAEAAAAAAAFXEAAAAAAAt\
        aGRscgAAAAAAAAAAdmlkZQAAAAAAAAAAAAAAAFZpZGVvSGFuZGxlcgAAAAEybWluZgAAABR2bWhkAAAAAQAAAAAAAAAAAAAAJGRpbmYAAAAc\
        ZHJlZgAAAAAAAAABAAAADHVybCAAAAABAAAA8nN0YmwAAACmc3RzZAAAAAAAAAABAAAAlmF2YzEAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAA\
        QAAkAEgAAABIAAAAAAAAAAEVTGF2YzYxLjE5LjEwMSBsaWJ4MjY0AAAAAAAAAAAAAAAY//8AAAAwYXZjQwFCwAr/4QAYZ0LACtkEf58BEAAA\
        AwAQAAADAIDxImSAAQAFaMuDyyAAAAAQcGFzcAAAAAEAAAABAAAAEHN0dHMAAAAAAAAAAAAAABBzdHNjAAAAAAAAAAAAAAAUc3RzegAAAAAA\
        AAAAAAAAAAAAABBzdGNvAAAAAAAAAAAAAAAobXZleAAAACB0cmV4AAAAAAAAAAEAAAABAAAAAAAAAAAAAAAAAAAAYXVkdGEAAABZbWV0YQAA\
        AAAAAAAhaGRscgAAAAAAAAAAbWRpcmFwcGwAAAAAAAAAAAAAAAAsaWxzdAAAACSpdG9vAAAAHGRhdGEAAAABAAAAAExhdmY2MS43LjEwMA==
        """)!
    private static let grey = Data(base64Encoded: """
        AAAAqG1vb2YAAAAQbWZoZAAAAAAAAAABAAAAkHRyYWYAAAAcdGZoZAACADgAAAABAAAQAAAAABgBAQAAAAAAFHRmZHQBAAAAAAAAAAAAAAAA\
        AABYdHJ1bgAAAgUAAAAQAAAAsAIAAAAAAAAYAAAACgAAAAoAAAAKAAAACgAAAAoAAAAKAAAACgAAAAoAAAAKAAAACgAAAAoAAAAKAAAACgAA\
        AAoAAAAKAAAAtm1kYXQAAAAUZYiEBLyYoAAgLycnJ111111114AAAAAGQZo4CXjYAAAABkGaVAJeNgAAAAZBmmAS8bAAAAAGQZqAEvGwAAAA\
        BkGaoBLxsAAAAAZBmsAS8bAAAAAGQZrgEvGwAAAABkGbABLxsAAAAAZBmyAS8bAAAAAGQZtAEvGwAAAABkGbYBLxsAAAAAZBm4AS8bAAAAAG\
        QZugEvGwAAAABkGbwBHxsAAAAAZBm+AQ8bA=
        """)!
}
