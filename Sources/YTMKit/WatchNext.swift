import Foundation

extension YTMClient {
    /// The ids of a song's Lyrics and Related pages and its comments' first page, from its watch-next tabs.
    /// `lyricsID` is nil when YouTube Music has no lyrics for it, `commentsToken` when its comments are off.
    public func watchNext(videoID: String) async throws -> WatchNext {
        Pages.watchNext(try await call("next", ["videoId": .string(videoID), "isAudioOnly": true]))
    }

    /// A song's lyrics, the best there are, in the order `preference` gives (see `LyricsPreference`).
    /// `browseID` is the song's `MPLYt…` (from `watchNext`), nil when YouTube Music has none; LRCLib
    /// is asked by the song's title, artist, album and length alone.
    public func lyrics(_ browseID: String?, title: String, artist: String, album: String?, duration: TimeInterval?,
                       preferring preference: LyricsPreference = .automatic) async throws -> Lyrics? {
        try await Self.bestLyrics(
            preferring: preference,
            timed: { [self] in
                guard let browseID else { return nil }
                return try await timedLyrics(browseID)
            },
            plain: { [self] in
                guard let browseID else { return nil }
                return try await lyrics(browseID)
            },
            lrclib: { [self] in
                try await lrclibLyrics(title: title, artist: artist, album: album, duration: duration)
            })
    }

    /// The order the sources are asked in, kept apart from the network so it's testable. A source that
    /// fails is passed over; only YouTube Music's plain lyrics failing is thrown, and only when nothing
    /// else turned up (an LRCLib miss isn't worth an error).
    static func bestLyrics(preferring preference: LyricsPreference,
                           timed: @escaping @Sendable () async throws -> Lyrics?,
                           plain: @escaping @Sendable () async throws -> Lyrics?,
                           lrclib: @escaping @Sendable () async throws -> Lyrics?) async throws -> Lyrics? {
        switch preference {
        case .automatic:
            if let found = try? await timed() { return found }
            async let other = try? lrclib()
            var found: Lyrics?, failure: (any Error)?
            do { found = try await plain() } catch { failure = error }
            let fallback = await other
            if let fallback, fallback.isSynced { return fallback }
            if let any = found ?? fallback { return any }
            if let failure { throw failure }
            return nil
        case .lrclib:
            let first = try? await lrclib()
            if let first, first.isSynced { return first }
            if let found = try? await timed() { return found }
            if let first { return first }
            return try await plain()
        case .youTubeMusic:
            if let found = try? await timed() { return found }
            return try await plain()
        }
    }

    /// A song's lyrics (`MPLYt…`, from `watchNext`) as music.youtube.com shows them, untimed;
    /// nil when YouTube Music says it has none.
    public func lyrics(_ browseID: String) async throws -> Lyrics? {
        Pages.lyrics(try await call("browse", ["browseId": .string(browseID)]))
    }

    /// The same page as the Android app gets it, timed line by line (the web client's has no
    /// timings). Nil when they aren't timed. Unsigned: lyrics aren't the account's.
    func timedLyrics(_ browseID: String) async throws -> Lyrics? {
        let request = Self.innerTubeRequest("browse", ["browseId": .string(browseID)], client: .androidMusic,
                                            web: await webConfig(), context: context)
        return Pages.timedLyrics(try await send(request))
    }

    /// A song's Related page (`MPTRt…`, from `watchNext`).
    public func related(_ browseID: String) async throws -> RelatedPage {
        Pages.related(try await call("browse", ["browseId": .string(browseID)]))
    }

    /// A song's description / credits (including ℗ copyright lines on official YouTube Music tracks).
    public func trackDescription(videoID: String) async throws -> String? {
        let response: JSON
        do {
            response = try await player(videoID, as: .visionOS, visitorData: await anonymousVisitorData())
        } catch YTMError.loginRequired, YTMError.ageRestricted, YTMError.premiumOnly, YTMError.unplayable {
            return nil   // refused to this anonymous client, though the account plays it: no credits to show
        }
        let raw = (response["videoDetails"]["shortDescription"].string
            ?? response["microformat"]["playerMicroformatRenderer"]["description"]["simpleText"].string)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return raw?.isEmpty == false ? raw : nil
    }
}

extension Pages {
    /// `next`'s tabs: Up next, Lyrics, Comments, Related. Lyrics is `unselectable` when there are none, Comments
    /// (then a message) when they're turned off.
    static func watchNext(_ v: JSON) -> WatchNext {
        let tabbed = v["contents"]["singleColumnMusicWatchNextResultsRenderer"]["tabbedRenderer"]
        let tabs = tabbed["watchNextTabbedResultsRenderer"]["tabs"].array.map { $0["tabRenderer"] }
        func id(_ prefix: String) -> String? {
            tabs.lazy.filter { $0["unselectable"].bool != true }
                .compactMap { $0["endpoint"]["browseEndpoint"]["browseId"].string }
                .first { $0.hasPrefix(prefix) }
        }
        let comments = tabs.lazy.filter { $0["unselectable"].bool != true }
            .map { $0["content"]["sectionListRenderer"]["continuations"][0]["reloadContinuationData"] }
            .compactMap { $0["continuation"].string }
            .first
        return WatchNext(lyricsID: id("MPLY"), relatedID: id("MPTR"), commentsToken: comments)
    }

    /// The lyrics page: one description shelf, its footer the source. A `messageRenderer`
    /// ("Lyrics not available") when there are none.
    static func lyrics(_ v: JSON) -> Lyrics? {
        let shelf = v["contents"]["sectionListRenderer"]["contents"][0]["musicDescriptionShelfRenderer"]
        guard let lines = text(shelf["description"]) else { return nil }
        return Lyrics(lines: lines.components(separatedBy: "\n").map { Lyrics.Line(text: $0, start: nil) },
                      source: text(shelf["footer"]))
    }

    /// The Android app's lyrics page: a `timedLyricsModel`, each line with its `cueRange` in
    /// milliseconds. Nil unless every line has one.
    static func timedLyrics(_ v: JSON) -> Lyrics? {
        let model = v["contents"]["elementRenderer"]["newElement"]["type"]["componentType"]["model"]
        let data = model["timedLyricsModel"]["lyricsData"]
        let lines = data["timedLyricsData"].array.compactMap { line -> Lyrics.Line? in
            guard let text = line["lyricLine"].string,
                  let ms = line["cueRange"]["startTimeMilliseconds"].double else { return nil }
            return Lyrics.Line(text: text, start: ms / 1000)
        }
        guard !lines.isEmpty, lines.count == data["timedLyricsData"].array.count else { return nil }
        return Lyrics(lines: lines, source: data["sourceMessage"].string)
    }

    /// The Related page: carousels (songs, playlists, other performances, similar artists, the
    /// artist's albums), then "About the artist" as a description shelf.
    static func related(_ v: JSON) -> RelatedPage {
        let contents = v["contents"]["sectionListRenderer"]["contents"]
        let about = contents.array.lazy.compactMap { text($0["musicDescriptionShelfRenderer"]["description"]) }.first
        return RelatedPage(shelves: shelves(contents), about: about)
    }
}
