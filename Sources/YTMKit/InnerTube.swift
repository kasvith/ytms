import Foundation

// MARK: - Protocol facts (the part YouTube changes)

/// An InnerTube client the requests go out as. Keep in step with yt-dlp's
/// `INNERTUBE_CLIENTS` (`yt_dlp/extractor/youtube/_base.py`); the profiles below match it as
/// of Dec 2026.
struct ClientProfile: Sendable {
    /// `context.client.clientName`.
    let name: String
    /// `X-YouTube-Client-Name`.
    let id: Int
    let version: String
    let userAgent: String
    /// Device fields the app clients send in their context (empty for the web client).
    var device: [String: JSON] = [:]

    static let musicOrigin = "https://music.youtube.com"
    /// A current Safari on macOS. Safari still reports 10_15_7 whatever the macOS version.
    static let safariUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/26.0 Safari/605.1.15"
    /// Accepts cookie consent, so anonymous requests get content, not a consent page.
    static let consentCookie = "SOCS=CAISAiAD"

    /// music.youtube.com's own client. The live version is read from the site's `ytcfg`;
    /// this one is used until then, or when the page can't be read.
    static let webRemix = ClientProfile(name: "WEB_REMIX", id: 67, version: "1.20261130.07.00", userAgent: safariUA)

    /// Plain stream URLs with no cipher and no PO token (yt-dlp `visionos`). Refuses
    /// "Made for Kids" videos.
    static let visionOS = ClientProfile(
        name: "VISIONOS", id: 101, version: "1.02",
        userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 "
            + "(KHTML, like Gecko) Version/26.0 Safari/605.1.15",
        device: ["deviceMake": "Apple", "deviceModel": "RealityDevice17,1",
                 "osName": "visionOS", "osVersion": "26.5.23O471"]
    )

    /// Plays the "Made for Kids" songs visionOS refuses, also without cipher or PO token
    /// (yt-dlp `ios_producer`).
    static let iosProducer = ClientProfile(
        name: "IOS_PRODUCER", id: 92, version: "0.147.945",
        userAgent: "com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)",
        device: ["deviceMake": "Apple", "deviceModel": "iPhone16,2",
                 "osName": "iPhone", "osVersion": "18.3.2.22D82"]
    )
}

// MARK: - Sign-in plug point

/// What a signed-in session adds to music.youtube.com requests. ytms is anonymous until the
/// M0 sign-in lands; a `Session` will conform to this and be passed to `YTMClient.setAuth(_:)`.
public protocol InnerTubeAuth: Sendable {
    /// Headers for a request to `origin` (e.g. `https://music.youtube.com`): `Cookie` (it
    /// replaces the anonymous consent cookie), `Authorization: SAPISIDHASH …`,
    /// `X-Goog-AuthUser`, and `X-Goog-PageId` for a brand channel.
    func headers(origin: String) async throws -> [String: String]
    /// Every response to a signed request, so its `Set-Cookie` lines can be merged back into
    /// the session (`HTTPCookie.cookies(withResponseHeaderFields:for:)`). Google treats a
    /// session that never takes the rotated cookies as stolen.
    func received(_ response: HTTPURLResponse) async
}

// MARK: - Errors

public enum YTMError: Error, Sendable, Hashable, LocalizedError {
    /// A non-2xx answer, with InnerTube's own `error.message` when it gave one.
    case http(status: Int, message: String)
    /// The answer wasn't what the parser needs.
    case badResponse(String)
    /// YouTube wants a signed-in user: a bot check ("Sign in to confirm you're not a bot") or
    /// a private video.
    case loginRequired(String)
    case ageRestricted(String)
    case premiumOnly(String)
    /// Removed, blocked where you are, or otherwise refused (`ERROR`, `UNPLAYABLE`).
    case unplayable(String)
    /// The player answered but listed nothing ytms can play.
    case noAudioStream

    public var errorDescription: String? {
        switch self {
        case .http(let status, let message):
            "YouTube Music answered HTTP \(status)" + (message.isEmpty ? "." : ": \(message)")
        case .badResponse(let what): "YouTube Music sent an answer ytms can't read (\(what))."
        case .loginRequired(let reason): "YouTube wants you to sign in to play this: \(reason)"
        case .ageRestricted:
            "This song is age-restricted. Age-restricted songs need a signed-in Premium account, "
                + "and ytms doesn't support that yet."
        case .premiumOnly: "This song is for YouTube Music Premium members only."
        case .unplayable(let reason): "This song can't be played: \(reason)"
        case .noAudioStream: "YouTube didn't offer a playable audio stream for this song."
        }
    }
}

// MARK: - Transport

/// `INNERTUBE_CLIENT_VERSION` and `VISITOR_DATA` from music.youtube.com's `ytcfg`.
struct WebConfig: Sendable {
    var version: String
    var visitorData: String
    var fetchedAt: Date
}

extension YTMClient {
    /// How long a scraped client version and visitor ID are trusted.
    static let webConfigTTL: TimeInterval = 24 * 3600
    /// After a failed scrape, how long to make do with the fallback before trying again.
    static let webConfigRetry: TimeInterval = 60

    /// POST `body` to music.youtube.com's `/youtubei/v1/{endpoint}` as `WEB_REMIX`.
    func call(_ endpoint: String, _ body: [String: JSON]) async throws -> JSON {
        var request = Self.musicRequest(endpoint, body, web: await webConfig(), context: context)
        if let auth {
            for (name, value) in try await auth.headers(origin: ClientProfile.musicOrigin) {
                request.setValue(value, forHTTPHeaderField: name)
            }
        }
        return try await send(request, signed: auth != nil)
    }

    /// The request `call` sends, before any sign-in headers: built apart so tests can read it.
    static func musicRequest(_ endpoint: String, _ body: [String: JSON], web: WebConfig, context: RequestContext)
        -> URLRequest {
        var client: [String: JSON] = [
            "clientName": .string(ClientProfile.webRemix.name),
            "clientVersion": .string(web.version),
            "hl": .string(context.hl),
            "gl": .string(context.gl),
            "timeZone": .string(context.timeZone.identifier),
            "utcOffsetMinutes": .number(Double(context.timeZone.secondsFromGMT() / 60)),
            "platform": "DESKTOP",
        ]
        if !web.visitorData.isEmpty { client["visitorData"] = .string(web.visitorData) }
        var payload = body
        payload["context"] = ["client": .object(client)]

        let origin = ClientProfile.musicOrigin
        var request = jsonRequest(URL(string: "\(origin)/youtubei/v1/\(endpoint)?prettyPrint=false")!, payload)
        request.setValue(ClientProfile.webRemix.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(String(ClientProfile.webRemix.id), forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(web.version, forHTTPHeaderField: "X-YouTube-Client-Version")
        if !web.visitorData.isEmpty { request.setValue(web.visitorData, forHTTPHeaderField: "X-Goog-Visitor-Id") }
        request.setValue(origin, forHTTPHeaderField: "Origin")
        request.setValue(origin, forHTTPHeaderField: "X-Origin")
        request.setValue(origin + "/", forHTTPHeaderField: "Referer")
        request.setValue(ClientProfile.consentCookie, forHTTPHeaderField: "Cookie")
        return request
    }

    /// A JSON POST that leaves cookie handling to us: URLSession's shared cookie store must
    /// never add YouTube's tracking cookies to anonymous requests (or mix them into a session).
    static func jsonRequest(_ url: URL, _ body: [String: JSON]) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSON.object(body).data()
        return request
    }

    /// Send, hand a `signed` request's response to the session (for `Set-Cookie`, errors
    /// included), and turn a non-2xx answer into `YTMError.http` with InnerTube's message.
    func send(_ request: URLRequest, signed: Bool = false) async throws -> JSON {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw YTMError.badResponse("not HTTP") }
        if signed { await auth?.received(http) }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSON(data: data))?["error"]["message"].string ?? ""
            throw YTMError.http(status: http.statusCode, message: message)
        }
        do { return try JSON(data: data) } catch { throw YTMError.badResponse("not JSON") }
    }

    /// The cached client version and visitor ID, read again when a day old. Concurrent
    /// callers share one fetch.
    func webConfig() async -> WebConfig {
        if let web, Date().timeIntervalSince(web.fetchedAt) < Self.webConfigTTL { return web }
        if let webTask { return await webTask.value }
        let task = Task { [session] in await Self.scrapeWebConfig(session) }
        webTask = task
        let fresh = await task.value
        web = fresh
        webTask = nil
        return fresh
    }

    /// Read `ytcfg` from music.youtube.com's HTML. On failure: the hard-coded version and no
    /// visitor ID, dated so it's tried again after `webConfigRetry`.
    static func scrapeWebConfig(_ session: URLSession) async -> WebConfig {
        var request = URLRequest(url: URL(string: ClientProfile.musicOrigin)!, timeoutInterval: 20)
        request.httpShouldHandleCookies = false
        request.setValue(ClientProfile.safariUA, forHTTPHeaderField: "User-Agent")
        request.setValue(ClientProfile.consentCookie, forHTTPHeaderField: "Cookie")
        if let (data, response) = try? await session.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let web = parseWebConfig(String(bytes: data, encoding: .utf8) ?? "") {
            return web
        }
        let retryAt = Date().addingTimeInterval(webConfigRetry - webConfigTTL)
        return WebConfig(version: ClientProfile.webRemix.version, visitorData: "", fetchedAt: retryAt)
    }

    static func parseWebConfig(_ html: String) -> WebConfig? {
        func value(_ key: String) -> String? {
            guard let start = html.range(of: "\"\(key)\":\"") else { return nil }
            let rest = html[start.upperBound...]
            return rest.firstIndex(of: "\"").map { String(rest[..<$0]) }.flatMap { $0.isEmpty ? nil : $0 }
        }
        guard let visitor = value("VISITOR_DATA") else { return nil }
        let version = value("INNERTUBE_CLIENT_VERSION") ?? value("INNERTUBE_CONTEXT_CLIENT_VERSION")
        return WebConfig(version: version ?? ClientProfile.webRemix.version, visitorData: visitor, fetchedAt: Date())
    }
}

/// Locale and time zone sent in every request's context.
struct RequestContext: Sendable {
    var hl: String
    var gl: String
    var timeZone: TimeZone
}
