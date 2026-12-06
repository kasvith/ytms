import Foundation

/// A row of Library › Downloads: a song downloaded on its own, or an album or playlist downloaded
/// whole (its songs, in order).
struct DownloadItem: Codable, Hashable, Sendable, Identifiable {
    enum Kind: String, Codable, Sendable {
        case song, album, playlist
    }

    /// The song's video id, or the album's (`MPREb_…`) or playlist's (`VL…`) browse id.
    let id: String
    let kind: Kind
    var title: String
    /// The artist, or the playlist's owner; may be empty.
    var subtitle: String
    var artworkURL: URL?
    var videoIDs: [String]

    /// "Album · Marsh · 11 songs", "Playlist · 24 songs", "Song · Ólafur Arnalds".
    var summary: String {
        let count = videoIDs.count == 1 ? "1 song" : "\(videoIDs.count) songs"
        let parts = switch kind {
        case .song: ["Song", subtitle]
        case .album: ["Album", subtitle, count]
        case .playlist: ["Playlist", subtitle, count]
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
