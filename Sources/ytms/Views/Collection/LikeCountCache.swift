import Foundation

/// Like counts fetched from YouTube's public metadata, as saved in Application Support/ytms/like-counts.json.
/// A count only drifts on the scale of days, so a visit within a day of the last one costs no round trip: the
/// counts are read back whole, and each one expires a day after it was fetched. An entry that can't be read (a
/// newer ytms's, say) is dropped, and the next save writes over it.
struct LikeCountCache: Codable, Equatable, Sendable {
    /// Each id's count, and when it was fetched.
    var entries: [String: Entry] = [:]

    struct Entry: Codable, Equatable, Sendable {
        var count: Int
        var fetchedAt: Date
    }

    /// A day.
    static let ttl: TimeInterval = 24 * 60 * 60

    /// The counts still inside the TTL, by id; the expired ones drop out of the next save.
    var counts: [String: Int] {
        let now = Date.now
        var live: [String: Int] = [:]
        live.reserveCapacity(entries.count)
        for (id, entry) in entries where now.timeIntervalSince(entry.fetchedAt) < Self.ttl {
            live[id] = entry.count
        }
        return live
    }

    /// The saved cache; empty when there's none, or one that can't be read.
    static func read(from url: URL) -> LikeCountCache {
        guard let data = try? Data(contentsOf: url),
              let cache = try? JSONDecoder().decode(LikeCountCache.self, from: data) else { return LikeCountCache() }
        return cache
    }

    func write(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
