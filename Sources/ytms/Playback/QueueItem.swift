import Foundation

/// One song in the play queue: just enough to show it and to resolve its stream.
struct QueueItem: Identifiable, Hashable, Sendable {
    let id = UUID()
    var videoID: String
    var title: String
    var artist: String
    var albumID: String?
    var artworkURL: URL?
    var duration: Double?
}
