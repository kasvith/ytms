import Foundation

/// YTMKit: the YouTube Music protocol (InnerTube transport, page parsers, stream resolution).
/// No UI; the app target depends on it. `YTMClient` is the whole public surface.
///
/// ```swift
/// let ytm = YTMClient()
/// let home = try await ytm.home()
/// let stream = try await ytm.stream(videoID: "BSTsnWoslP4")
/// let player = AVPlayer(url: stream.url)
/// ```
public actor YTMClient {
    let session: URLSession
    let context: RequestContext
    /// The signed-in session, when there is one (see `InnerTubeAuth`).
    var auth: (any InnerTubeAuth)?
    var web: WebConfig?
    var webTask: Task<WebConfig, Never>?
    /// Per client name: whether googlevideo cuts its file URLs off at 1 MiB here.
    var cutOff: [String: Bool] = [:]
    /// The signed-in account's Premium status, once `account()` has learned it.
    var isPremium: Bool?
    let solver: ChallengeSolver

    /// - Parameters:
    ///   - session: what every request goes through; cookies are never stored or sent by it.
    ///   - hl, gl: language and country of titles and results.
    ///   - timeZone: sent as the web client does (YouTube Music uses it for "today" and history).
    public init(session: URLSession = .shared, hl: String = "en", gl: String = "US",
                timeZone: TimeZone = .current, auth: (any InnerTubeAuth)? = nil) {
        self.session = session
        self.context = RequestContext(hl: hl, gl: gl, timeZone: timeZone)
        self.auth = auth
        self.solver = ChallengeSolver(session: session)
    }

    /// Sign in (a session) or out (nil); takes effect from the next request. What was learned
    /// about the last account (its visitor ID, Premium, whether its files play) is dropped.
    public func setAuth(_ auth: (any InnerTubeAuth)?) {
        self.auth = auth
        web = nil
        webTask = nil
        isPremium = nil
        cutOff[ClientProfile.webRemix.name] = nil
    }

    /// The home feed, or the feed for one of its mood chips.
    public func home(chip: MoodChip? = nil) async throws -> HomePage {
        var body: [String: JSON] = ["browseId": "FEmusic_home"]
        if let chip { body["params"] = .string(chip.params) }
        return Pages.home(try await call("browse", body))
    }

    /// More home shelves, from `HomePage.continuation`.
    public func home(continuation: String) async throws -> HomePage {
        Pages.homeContinuation(try await call("browse", ["continuation": .string(continuation)]))
    }

    public func search(_ query: String, filter: SearchFilter? = nil) async throws -> SearchResults {
        var body: [String: JSON] = ["query": .string(query)]
        if let filter { body["params"] = .string(filter.params) }
        return Pages.search(try await call("search", body), filtered: filter != nil)
    }

    /// The next page of a filtered search, from `SearchResults.continuation`.
    public func search(continuation: String) async throws -> SearchResults {
        Pages.searchContinuation(try await call("search", ["continuation": .string(continuation)]))
    }

    /// An album's (`MPREb_…`) or a playlist's (`VL…`) page, with its first songs.
    public func collection(_ browseID: String) async throws -> CollectionPage {
        let v = try await call("browse", ["browseId": .string(browseID)])
        guard let page = Pages.collection(v, browseID: browseID) else {
            throw YTMError.badResponse("no album or playlist at \(browseID)")
        }
        return page
    }

    /// An artist's page (`UC…`).
    public func artist(_ browseID: String) async throws -> ArtistPage {
        guard let page = Pages.artist(try await call("browse", ["browseId": .string(browseID)])) else {
            throw YTMError.badResponse("no artist at \(browseID)")
        }
        return page
    }

    /// More of a playlist's songs, from `CollectionPage.continuation`.
    public func collection(continuation: String) async throws -> (tracks: [Track], continuation: String?) {
        Pages.playlist(try await call("browse", ["continuation": .string(continuation)]))
    }

    /// A URL AVPlayer can play for `videoID`. Resolve again once `expiresAt` has passed.
    public func stream(videoID: String) async throws -> ResolvedStream {
        await withPlaylist(try await resolveStream(videoID: videoID))
    }
}
