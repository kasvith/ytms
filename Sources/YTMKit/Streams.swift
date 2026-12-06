import Foundation

/// Stream resolution, anonymous: the visionOS client's plain itag 140 file, its HLS manifest
/// where googlevideo cuts files off at 1 MiB, and iOS Producer for "Made for Kids" songs.
/// Signed-in Premium (itag 141 with the `n`/`sig` challenges solved) comes later.
extension YTMClient {
    /// googlevideo refuses visionOS file bytes past this offset on networks in a PO-token
    /// experiment (Nov 2026); HLS segments still play there.
    static let cutOffOffset: Int64 = 1 << 20

    func resolveStream(videoID: String) async throws -> ResolvedStream {
        let visitorData = await webConfig().visitorData
        do {
            return try await stream(from: player(videoID, as: .visionOS, visitorData: visitorData), client: .visionOS)
        } catch YTMError.unplayable(let reason) {
            // visionOS answers a "Made for Kids" song as it does a missing one; iOS Producer
            // plays the former. Otherwise the first answer stands.
            guard let player = try? await player(videoID, as: .iosProducer, visitorData: visitorData),
                  let stream = try? await stream(from: player, client: .iosProducer) else {
                throw YTMError.unplayable(reason)
            }
            return stream
        }
    }

    /// `/player` on www.youtube.com as an app client, refusals thrown as typed errors.
    func player(_ videoID: String, as profile: ClientProfile, visitorData: String) async throws -> JSON {
        var client = profile.device
        client["clientName"] = .string(profile.name)
        client["clientVersion"] = .string(profile.version)
        client["userAgent"] = .string(profile.userAgent)
        // English whatever the app's language: refusal reasons are matched as English text.
        client["hl"] = "en"
        client["gl"] = .string(context.gl)
        if !visitorData.isEmpty { client["visitorData"] = .string(visitorData) }
        let url = URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!
        var request = Self.jsonRequest(url, [
            "context": ["client": .object(client)],
            "videoId": .string(videoID),
            "contentCheckOk": true,
            "racyCheckOk": true,
        ])
        request.setValue(profile.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(String(profile.id), forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(profile.version, forHTTPHeaderField: "X-YouTube-Client-Version")
        if !visitorData.isEmpty { request.setValue(visitorData, forHTTPHeaderField: "X-Goog-Visitor-Id") }
        request.setValue("https://www.youtube.com", forHTTPHeaderField: "Origin")
        let response = try await send(request)
        if let error = Self.playabilityError(response["playabilityStatus"]) { throw error }
        return response
    }

    /// The file, unless it's cut off here and there's HLS to play instead.
    func stream(from player: JSON, client: ClientProfile) async throws -> ResolvedStream {
        let file = Self.fileStream(player)
        let hls = Self.hlsStream(player)
        if let file, let hls, await isCutOff(file, client: client) { return hls }
        guard let stream = file ?? hls else { throw YTMError.noAudioStream }
        return stream
    }

    /// Whether googlevideo refuses this client's file bytes past 1 MiB on this network: one
    /// ranged GET just past the mark (403 there means cut off).
    /// ponytail: probed once per client per run; probe per song if networks flip mid-session.
    func isCutOff(_ file: ResolvedStream, client: ClientProfile) async -> Bool {
        guard let length = file.contentLength, length > Self.cutOffOffset else { return false }
        if let known = cutOff[client.name] { return known }
        var request = URLRequest(url: file.url, timeoutInterval: 10)
        request.httpShouldHandleCookies = false
        request.setValue(client.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("bytes=\(Self.cutOffOffset)-\(Self.cutOffOffset + 1023)", forHTTPHeaderField: "Range")
        // Offline or odd answers: no verdict, and the file is tried.
        guard let (_, response) = try? await session.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode,
              status == 403 || (200..<300).contains(status) else { return false }
        cutOff[client.name] = status == 403
        return status == 403
    }

    // MARK: Reading the player response

    /// itag 140 (AAC-LC 128 kbps in MP4) with a plain URL. A dubbed video lists each itag
    /// once per language: the original track, else the default one.
    static func fileStream(_ player: JSON) -> ResolvedStream? {
        let formats = player["streamingData"]["adaptiveFormats"].array
            .filter { $0["itag"].int == 140 && $0["url"].string != nil }
        guard let f = formats.first(where: isOriginalTrack)
                ?? formats.first(where: { $0["audioTrack"]["audioIsDefault"].bool == true }) ?? formats.first,
              let url = URL(string: f["url"].string ?? "") else { return nil }
        return ResolvedStream(
            url: url, isHLS: false, mimeType: f["mimeType"].string ?? "audio/mp4",
            bitrate: f["averageBitrate"].int ?? f["bitrate"].int,
            contentLength: f["contentLength"].string.flatMap { Int64($0) },
            duration: f["approxDurationMs"].double.map { $0 / 1000 } ?? player["videoDetails"]["lengthSeconds"].double,
            loudnessDb: f["loudnessDb"].double ?? trackLoudness(player),
            expiresAt: expiry(url), hlsURL: hlsURL(player)
        )
    }

    static func hlsStream(_ player: JSON) -> ResolvedStream? {
        guard let url = hlsURL(player) else { return nil }
        return ResolvedStream(
            url: url, isHLS: true, mimeType: "application/vnd.apple.mpegurl", bitrate: nil, contentLength: nil,
            duration: player["videoDetails"]["lengthSeconds"].double, loudnessDb: trackLoudness(player),
            expiresAt: expiry(url), hlsURL: url
        )
    }

    static func hlsURL(_ player: JSON) -> URL? {
        player["streamingData"]["hlsManifestUrl"].string.flatMap(URL.init(string:))
    }

    /// `xtags` is URL-safe base64 of a protobuf holding `acont=original` on a video's original
    /// audio track (`acont=dubbed` on its dubs).
    static func isOriginalTrack(_ format: JSON) -> Bool {
        guard var b64 = format["xtags"].string?.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/") else { return false }
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        return Data(base64Encoded: b64).map { $0.range(of: Data("original".utf8)) != nil } ?? false
    }

    /// The track's loudness above YouTube's target, from `playerConfig.audioConfig`.
    static func trackLoudness(_ player: JSON) -> Double? {
        let config = player["playerConfig"]["audioConfig"]
        if let db = config["loudnessDb"].double { return db }
        guard let track = config["trackAbsoluteLoudnessLkfs"].double ?? config["perceptualLoudnessDb"].double
        else { return nil }
        return track - (config["loudnessTargetLkfs"].double ?? -14)
    }

    /// googlevideo URLs carry their expiry as `expire=<unix s>` (files) or as the path
    /// segment after `expire` (HLS manifests).
    static func expiry(_ url: URL) -> Date? {
        let path = url.pathComponents
        let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "expire" }?.value
            ?? path.firstIndex(of: "expire").flatMap { path.dropFirst($0 + 1).first }
        return raw.flatMap(TimeInterval.init).map(Date.init(timeIntervalSince1970:))
    }

    /// `playabilityStatus` → a typed refusal; nil when it plays. Reasons come in English
    /// (the player is always asked with `hl=en`).
    static func playabilityError(_ status: JSON) -> YTMError? {
        let code = status["status"].string ?? "UNPLAYABLE"
        guard code != "OK" else { return nil }
        let reason = status["reason"].string
            ?? Pages.text(status["errorScreen"]["playerErrorMessageRenderer"]["reason"]) ?? code
        let lower = reason.lowercased()
        if code.hasPrefix("AGE_") || ["your age", "age-restricted", "inappropriate"].contains(where: lower.contains) {
            return .ageRestricted(reason)
        }
        if lower.contains("premium") { return .premiumOnly(reason) }
        if code == "LOGIN_REQUIRED" { return .loginRequired(reason) }
        return .unplayable(reason)
    }
}
