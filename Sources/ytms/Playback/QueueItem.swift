import Foundation

/// One song in the play queue: just enough to show it and to resolve its stream.
struct QueueItem: Identifiable, Hashable, Sendable, Codable {
    let id = UUID()
    var videoID: String
    var title: String
    var artist: String
    /// The first linked artist's page (`UC…`), for Go to Artist.
    var artistID: String?
    var albumID: String?
    /// The album's name, for finding the song's lyrics on LRCLib.
    var album: String?
    var artworkURL: URL?
    var duration: Double?
    /// A music video or upload: its picture is 16:9 (`videoArtwork`), not square album art.
    var isVideo = false
    /// Added by Autoplay when the queue ran low, not by the listener.
    var isAutoplay = false

    /// All but `id`, which is new each launch.
    private enum CodingKeys: String, CodingKey {
        case videoID, title, artist, artistID, albumID, album, artworkURL, duration, isVideo, isAutoplay
    }

    /// A video's own 16:9 picture at 1280×720, whatever crop the list it came from showed.
    var videoArtwork: URL? { URL(string: "https://i.ytimg.com/vi/\(videoID)/maxresdefault.jpg") }
}
