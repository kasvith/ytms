import Foundation

/// A song's watch-next tabs: its Lyrics and Related pages, and its comments' first page.
public struct WatchNext: Sendable, Hashable {
    public let lyricsID: String?
    public let relatedID: String?
    public let commentsToken: String?
}

/// A song's lyrics: YouTube Music's or LRCLib's, timed when either has timings.
public struct Lyrics: Sendable, Hashable {
    public struct Line: Sendable, Hashable {
        public let text: String
        /// Seconds into the song it's sung at; nil in plain lyrics.
        public let start: TimeInterval?
    }

    /// The lines, an empty one between verses (or, timed, for a pause).
    public let lines: [Line]
    /// Where they're from ("Source: Musixmatch", "LRCLib").
    public let source: String?

    /// Timed lyrics, which follow the song.
    public var isSynced: Bool { lines.first?.start != nil }

    /// The line being sung at `time`: the last one started. Nil before the first, and in plain lyrics.
    public func line(at time: TimeInterval) -> Int? {
        lines.lastIndex { ($0.start ?? .infinity) <= time }
    }
}

/// Now Playing's Related tab: songs, playlists and artists like the song, then a word about its artist.
public struct RelatedPage: Sendable, Hashable {
    public let shelves: [Shelf]
    /// "About the artist", when YouTube Music has it.
    public let about: String?

    public init(shelves: [Shelf], about: String?) {
        self.shelves = shelves
        self.about = about
    }
}
