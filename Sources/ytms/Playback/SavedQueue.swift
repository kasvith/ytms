import Foundation

/// What was playing at quit: the queue, the song and where in it. ytms opens on it, paused.
struct SavedQueue: Codable, Equatable {
    var items: [QueueItem]
    var index: Int
    var position: Double
    var source: String?

    nonisolated static let url = URL.applicationSupportDirectory.appending(path: "ytms/queue.json")

    static func read(from url: URL = url) -> SavedQueue? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }

    /// Nothing playing: the file goes, so the next launch opens on nothing.
    static func write(_ saved: SavedQueue?, to url: URL = url) {
        guard let saved, let data = try? JSONEncoder().encode(saved) else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
