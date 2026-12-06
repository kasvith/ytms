import Foundation

/// InnerTube renderers → models. Every reader is defensive: an unknown renderer, or a known
/// one missing what we need, is skipped, so a page comes back partial rather than failing.
enum Pages {
    // MARK: Home (`browse` FEmusic_home)

    static func home(_ v: JSON) -> HomePage {
        let tab = v["contents"]["singleColumnBrowseResultsRenderer"]["tabs"][0]["tabRenderer"]
        let list = tab["content"]["sectionListRenderer"]
        let chips = list["header"]["chipCloudRenderer"]["chips"].array.compactMap { chip -> MoodChip? in
            let r = chip["chipCloudChipRenderer"]
            guard let title = text(r["text"]), let params = r["navigationEndpoint"]["browseEndpoint"]["params"].string
            else { return nil }
            return MoodChip(title: title, params: params)
        }
        return HomePage(chips: chips, shelves: shelves(list["contents"]), continuation: nextToken(list))
    }

    /// A `browse` answer to a home continuation token.
    static func homeContinuation(_ v: JSON) -> HomePage {
        let list = v["continuationContents"]["sectionListContinuation"]
        return HomePage(chips: [], shelves: shelves(list["contents"]), continuation: nextToken(list))
    }

    // MARK: Search

    /// A `search` answer. Unfiltered results are a top-result card and then either titled
    /// shelves (`musicShelfRenderer`) or, since late 2026, one row per `itemSectionRenderer`,
    /// which become one untitled shelf. Filtered results are a single shelf with a token.
    static func search(_ v: JSON, filtered: Bool) -> SearchResults {
        let tab = v["contents"]["tabbedSearchResultsRenderer"]["tabs"][0]["tabRenderer"]
        let contents = tab["content"]["sectionListRenderer"]["contents"].array
        // Unfiltered rows lead with their kind ("Song • Queen • …"); filtered rows don't.
        let labelled = !filtered
        var top: ShelfItem?
        var sections: [Shelf] = []
        var flat: [ShelfItem] = []
        var token: String?
        for section in contents {
            if !section["musicCardShelfRenderer"].isNull {
                top = top ?? topResult(section["musicCardShelfRenderer"])
            } else if !section["itemSectionRenderer"].isNull {
                flat += section["itemSectionRenderer"]["contents"].array.compactMap { item($0, labelled: labelled) }
            } else if let shelf = shelf(section, labelled: labelled) {
                sections.append(shelf)
                token = token ?? nextToken(section["musicShelfRenderer"])
            }
        }
        if !flat.isEmpty { sections.append(Shelf(title: nil, items: flat)) }
        return SearchResults(topResult: top, sections: sections, continuation: token)
    }

    /// A `search` answer to a filtered search's continuation token: its rows as one untitled
    /// shelf. Comes as `musicShelfContinuation`, or as items to append with the next token
    /// on a trailing `continuationItemRenderer`.
    static func searchContinuation(_ v: JSON) -> SearchResults {
        let shelf = v["continuationContents"]["musicShelfContinuation"]
        let rows = shelf.isNull
            ? v["onResponseReceivedActions"][0]["appendContinuationItemsAction"]["continuationItems"].array
            : shelf["contents"].array
        let items = rows.compactMap { item($0, labelled: false) }
        let token = nextToken(shelf) ?? itemToken(rows)
        return SearchResults(topResult: nil, sections: [Shelf(title: nil, items: items)], continuation: token)
    }

    /// A playlist page's songs (Liked Music is `VLLM`), or the next page of them. Rows come in
    /// `musicPlaylistShelfRenderer` (`musicShelfRenderer` on some), or as items to append;
    /// more follow a trailing `continuationItemRenderer`.
    static func playlist(_ v: JSON) -> (tracks: [Track], continuation: String?) {
        let section = v["contents"]["twoColumnBrowseResultsRenderer"]["secondaryContents"]["sectionListRenderer"]
        let first = section["contents"][0]
        let continued = v["continuationContents"]
        let shelf = [first["musicPlaylistShelfRenderer"], first["musicShelfRenderer"],
                     continued["musicPlaylistShelfContinuation"], continued["musicShelfContinuation"]]
            .first { !$0.isNull }
        let rows = shelf?["contents"].array
            ?? v["onResponseReceivedActions"][0]["appendContinuationItemsAction"]["continuationItems"].array
        let tracks = rows.compactMap { row -> Track? in
            if case .track(let track)? = item(row, labelled: false) { track } else { nil }
        }
        return (tracks, shelf.flatMap(nextToken) ?? itemToken(rows))
    }

    /// An album's or a playlist's page: the head (`musicResponsiveHeaderRenderer`, wrapped in an
    /// editable header on the account's own playlists) and the first songs. An album's rows carry
    /// no cover or album of their own: they get the album's.
    static func collection(_ v: JSON, browseID: String) -> CollectionPage? {
        let tab = v["contents"]["twoColumnBrowseResultsRenderer"]["tabs"][0]["tabRenderer"]
        let head = tab["content"]["sectionListRenderer"]["contents"][0]
        let editable = head["musicEditablePlaylistDetailHeaderRenderer"]["header"]["musicResponsiveHeaderRenderer"]
        let h = editable.isNull ? head["musicResponsiveHeaderRenderer"] : editable
        guard let title = text(h["title"]) else { return nil }
        let thumbs = thumbnails(h["thumbnail"])
        let artists = artistLinks(h["straplineTextOne"]["runs"].array)
        let isAlbum = browseID.hasPrefix("MPRE")
        var (tracks, token) = playlist(v)
        if isAlbum {
            tracks = tracks.map { t in
                Track(videoID: t.videoID, title: t.title, artists: t.artists.isEmpty ? artists : t.artists,
                      album: t.album ?? BrowseLink(name: title, browseID: browseID), duration: t.duration,
                      thumbnails: t.thumbnails.isEmpty ? thumbs : t.thumbnails, isExplicit: t.isExplicit,
                      isVideo: t.isVideo)
            }
        }
        return CollectionPage(title: title, subtitle: text(h["subtitle"]) ?? "", artists: artists,
                              summary: text(h["secondSubtitle"]), thumbnails: thumbs, isAlbum: isAlbum,
                              tracks: tracks, continuation: token)
    }

    /// An artist's page: an immersive header (a wide banner), or a visual one on smaller artists
    /// (with a square picture of its own); the square picture is also the page's microformat one.
    static func artist(_ v: JSON) -> ArtistPage? {
        let immersive = v["header"]["musicImmersiveHeaderRenderer"]
        let h = immersive.isNull ? v["header"]["musicVisualHeaderRenderer"] : immersive
        guard let name = text(h["title"]) else { return nil }
        let tab = v["contents"]["singleColumnBrowseResultsRenderer"]["tabs"][0]["tabRenderer"]
        let contents = tab["content"]["sectionListRenderer"]["contents"]
        let square = thumbnailList(v["microformat"]["microformatDataRenderer"]["thumbnail"]["thumbnails"])
        let songs = contents.array.lazy
            .compactMap { $0["musicShelfRenderer"]["bottomEndpoint"]["browseEndpoint"]["browseId"].string }.first
        return ArtistPage(name: name, banner: thumbnails(h["thumbnail"]),
                          portrait: square.isEmpty ? thumbnails(h["foregroundThumbnail"]) : square,
                          shelves: shelves(contents), songsPlaylist: songs)
    }

    // MARK: Shelves and items

    static func shelves(_ contents: JSON) -> [Shelf] {
        contents.array.compactMap { shelf($0, labelled: false) }
    }

    /// A carousel (home) or list shelf (search); nil for any other renderer or an empty shelf.
    static func shelf(_ section: JSON, labelled: Bool) -> Shelf? {
        let carousel = section["musicCarouselShelfRenderer"]
        let list = section["musicShelfRenderer"]
        let (title, contents) = carousel.isNull
            ? (text(list["title"]), list["contents"])
            : (text(carousel["header"]["musicCarouselShelfBasicHeaderRenderer"]["title"]), carousel["contents"])
        let items = contents.array.compactMap { item($0, labelled: labelled) }
        return items.isEmpty ? nil : Shelf(title: title, items: items)
    }

    static func item(_ v: JSON, labelled: Bool) -> ShelfItem? {
        if !v["musicResponsiveListItemRenderer"].isNull {
            return listItem(v["musicResponsiveListItemRenderer"], labelled: labelled)
        }
        if !v["musicTwoRowItemRenderer"].isNull { return twoRowItem(v["musicTwoRowItemRenderer"]) }
        return nil
    }

    /// A row: title in the first flex column, the rest ("Queen • A Night at the Opera • 5:55",
    /// "2.7B plays") in the others. A row that opens a page has a browse `navigationEndpoint`
    /// of its own; one that plays has a video id.
    static func listItem(_ r: JSON, labelled: Bool) -> ShelfItem? {
        let columns = r["flexColumns"].array.map { $0["musicResponsiveListItemFlexColumnRenderer"]["text"] }
        guard let titleRuns = columns.first, let title = text(titleRuns) else { return nil }
        let detail = columns.dropFirst().flatMap { $0["runs"].array }
        let thumbs = thumbnails(r["thumbnail"])
        let explicit = isExplicit(r["badges"])
        if let card = card(r["navigationEndpoint"], title: title, detail: columns.dropFirst().first ?? .null,
                           thumbnails: thumbs, explicit: explicit) {
            return card
        }
        // Podcast episodes carry their id only on the play button.
        let playButton = r["overlay"]["musicItemThumbnailOverlayRenderer"]["content"]["musicPlayButtonRenderer"]
        let videoID = r["playlistItemData"]["videoId"].string
            ?? titleRuns["runs"][0]["navigationEndpoint"]["watchEndpoint"]["videoId"].string
            ?? playButton["playNavigationEndpoint"]["watchEndpoint"]["videoId"].string
        guard let videoID else { return nil }
        // Playlist rows put the length in a fixed column.
        let fixed = r["fixedColumns"][0]["musicResponsiveListItemFixedColumnRenderer"]["text"]["runs"].array
        let watch = titleRuns["runs"][0]["navigationEndpoint"]["watchEndpoint"]
        return .track(track(videoID, title: title, detail: detail + fixed, labelled: labelled,
                            thumbnails: thumbs, explicit: explicit,
                            watch: watch.isNull ? playButton["playNavigationEndpoint"]["watchEndpoint"] : watch))
    }

    /// A square or round card (album, playlist, artist, or a song shown as a card).
    static func twoRowItem(_ r: JSON) -> ShelfItem? {
        guard let title = text(r["title"]) else { return nil }
        let nav = r["navigationEndpoint"]
        let thumbs = thumbnails(r["thumbnailRenderer"])
        let explicit = isExplicit(r["subtitleBadges"])
        if let videoID = nav["watchEndpoint"]["videoId"].string {
            return .track(track(videoID, title: title, detail: r["subtitle"]["runs"].array, labelled: false,
                                thumbnails: thumbs, explicit: explicit, watch: nav["watchEndpoint"]))
        }
        return card(nav, title: title, detail: r["subtitle"], thumbnails: thumbs, explicit: explicit)
    }

    /// Search's top result: an artist, album, playlist or song as one big card.
    static func topResult(_ r: JSON) -> ShelfItem? {
        guard let title = text(r["title"]) else { return nil }
        let titleNav = r["title"]["runs"][0]["navigationEndpoint"]
        let nav = titleNav.isNull ? r["onTap"] : titleNav
        let thumbs = thumbnails(r["thumbnail"])
        let explicit = isExplicit(r["subtitleBadges"])
        if let videoID = nav["watchEndpoint"]["videoId"].string {
            return .track(track(videoID, title: title, detail: r["subtitle"]["runs"].array, labelled: true,
                                thumbnails: thumbs, explicit: explicit, watch: nav["watchEndpoint"]))
        }
        return card(nav, title: title, detail: r["subtitle"], thumbnails: thumbs, explicit: explicit)
    }

    /// What a browse endpoint opens, by its page type. A mix plays straight from a
    /// `watchPlaylistEndpoint`; its page is the playlist's `VL` id.
    static func card(_ nav: JSON, title: String, detail: JSON, thumbnails: [Thumbnail], explicit: Bool)
        -> ShelfItem? {
        let subtitle = text(detail) ?? ""
        if let playlistID = nav["watchPlaylistEndpoint"]["playlistId"].string {
            return .playlist(PlaylistCard(browseID: "VL" + playlistID, title: title, subtitle: subtitle,
                                          thumbnails: thumbnails))
        }
        guard let id = nav["browseEndpoint"]["browseId"].string else { return nil }
        switch pageType(nav) {
        case "MUSIC_PAGE_TYPE_ALBUM", "MUSIC_PAGE_TYPE_AUDIOBOOK":
            return .album(AlbumCard(browseID: id, title: title, subtitle: subtitle,
                                    artists: artistLinks(detail["runs"].array), thumbnails: thumbnails,
                                    isExplicit: explicit))
        case "MUSIC_PAGE_TYPE_ARTIST", "MUSIC_PAGE_TYPE_USER_CHANNEL":
            return .artist(ArtistCard(browseID: id, name: title, subtitle: subtitle, thumbnails: thumbnails))
        case "MUSIC_PAGE_TYPE_PLAYLIST", "MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE":
            return .playlist(PlaylistCard(browseID: id, title: title, subtitle: subtitle, thumbnails: thumbnails))
        default:
            return nil
        }
    }

    /// A track from its detail runs: linked artists and album by page type, the length by its
    /// "m:ss" shape. Unlinked artists are the names before the first " • " (after the kind
    /// label, on `labelled` rows).
    static func track(_ videoID: String, title: String, detail: [JSON], labelled: Bool,
                      thumbnails: [Thumbnail], explicit: Bool, watch: JSON = .null) -> Track {
        var artists = artistLinks(detail)
        if artists.isEmpty {
            let segments = detail.split { $0["text"].string?.trimmingCharacters(in: .whitespaces) == "•" }
            if let names = segments.dropFirst(labelled ? 1 : 0).first {
                artists = names.compactMap(\.["text"].string)
                    .filter { $0.contains { $0.isLetter || $0.isNumber } }
                    .map { BrowseLink(name: $0, browseID: nil) }
            }
        }
        let album = detail.first { pageType($0["navigationEndpoint"]) == "MUSIC_PAGE_TYPE_ALBUM" }
            .flatMap { run in run["text"].string.map { BrowseLink(name: $0, browseID: browseID(run)) } }
        let duration = detail.lazy.compactMap { $0["text"].string.flatMap(parseDuration) }.first
        // ATV is a song with album art; OMV (official video) and UGC (upload) are 16:9 videos.
        let type = watch["watchEndpointMusicSupportedConfigs"]["watchEndpointMusicConfig"]["musicVideoType"].string
        return Track(videoID: videoID, title: title, artists: artists, album: album, duration: duration,
                     thumbnails: thumbnails, isExplicit: explicit,
                     isVideo: type == "MUSIC_VIDEO_TYPE_OMV" || type == "MUSIC_VIDEO_TYPE_UGC")
    }

    // MARK: Small readers

    /// A text object's runs joined, or `simpleText`; nil when empty.
    static func text(_ v: JSON) -> String? {
        let s = v["simpleText"].string ?? v["runs"].array.compactMap(\.["text"].string).joined()
        return s.isEmpty ? nil : s
    }

    /// The thumbnails under a `musicThumbnailRenderer` wrapper.
    static func thumbnails(_ v: JSON) -> [Thumbnail] {
        thumbnailList(v["musicThumbnailRenderer"]["thumbnail"]["thumbnails"])
    }

    static func thumbnailList(_ v: JSON) -> [Thumbnail] {
        v.array.compactMap { t in
            guard var raw = t["url"].string else { return nil }
            if raw.hasPrefix("//") { raw = "https:" + raw }
            guard let url = URL(string: raw) else { return nil }
            return Thumbnail(url: url, width: t["width"].int ?? 0, height: t["height"].int ?? 0)
        }
    }

    static func pageType(_ nav: JSON) -> String? {
        let configs = nav["browseEndpoint"]["browseEndpointContextSupportedConfigs"]
        return configs["browseEndpointContextMusicConfig"]["pageType"].string
    }

    static func browseID(_ run: JSON) -> String? {
        run["navigationEndpoint"]["browseEndpoint"]["browseId"].string
    }

    /// Linked artists and channels; for a podcast episode, its show.
    static func artistLinks(_ runs: [JSON]) -> [BrowseLink] {
        let types: Set = [
            "MUSIC_PAGE_TYPE_ARTIST", "MUSIC_PAGE_TYPE_USER_CHANNEL", "MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE",
        ]
        return runs.compactMap { run in
            guard let type = pageType(run["navigationEndpoint"]), types.contains(type),
                  let name = run["text"].string else { return nil }
            return BrowseLink(name: name, browseID: browseID(run))
        }
    }

    static func isExplicit(_ badges: JSON) -> Bool {
        badges.array.contains { $0["musicInlineBadgeRenderer"]["icon"]["iconType"].string == "MUSIC_EXPLICIT_BADGE" }
    }

    /// "5:55" or "1:02:03" → seconds; nil for anything else ("2.7B plays").
    static func parseDuration(_ s: String) -> TimeInterval? {
        let parts = s.split(separator: ":", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { UInt($0) }
        guard (2...3).contains(parts.count), numbers.count == parts.count else { return nil }
        return TimeInterval(numbers.reduce(0) { $0 * 60 + $1 })
    }

    /// A renderer's `continuations[0].nextContinuationData.continuation`.
    static func nextToken(_ r: JSON) -> String? {
        r["continuations"][0]["nextContinuationData"]["continuation"].string ?? itemToken(r["contents"].array)
    }

    /// The token on a trailing "load more" item.
    static func itemToken(_ items: [JSON]) -> String? {
        items.lazy.compactMap {
            $0["continuationItemRenderer"]["continuationEndpoint"]["continuationCommand"]["token"].string
        }.first
    }
}
