import Foundation

/// The account's playlists, changed: a song added to one, a new one made with a song in it.
extension YTMClient {
    /// Adds a song to one of the account's playlists (`VL…` or its bare id). `false`, and nothing
    /// added, when the song is there already: YouTube Music checks, as its own Save to playlist does.
    public func addToPlaylist(_ playlistID: String, videoID: String) async throws -> Bool {
        guard auth != nil else { throw YTMError.signedOut }
        let body = Self.addBody(playlistID: playlistID, videoID: videoID)
        return try Self.added(try await call("browse/edit_playlist", body))
    }

    /// Makes a playlist holding `videoIDs`; its id, without `VL`.
    public func createPlaylist(title: String, description: String, privacy: PlaylistPrivacy,
                               videoIDs: [String]) async throws -> String {
        guard auth != nil else { throw YTMError.signedOut }
        let body = Self.createBody(title: title, description: description, privacy: privacy, videoIDs: videoIDs)
        let answer = try await call("playlist/create", body)
        try Self.check(answer)
        guard let id = answer["playlistId"].string else { throw YTMError.badResponse("no playlistId") }
        return id
    }

    /// The account's playlists that have the song, by bare id: one ask for all of them, as youtube.com's "Save to
    /// playlist" ticks them. YouTube Music's own answer lists the playlists but not which have the song;
    /// youtube.com's says, for the same account. It catches up with an edit a few seconds late.
    public func playlists(holding videoID: String) async throws -> Set<String> {
        guard auth != nil else { throw YTMError.signedOut }
        let body: [String: JSON] = ["videoIds": [.string(videoID)], "excludeWatchLater": true]
        guard let held = Self.holding(try await call("playlist/get_add_to_playlist", body, as: .web)) else {
            throw YTMError.badResponse("no playlists listed")
        }
        return held
    }

    /// Takes a song out of one of the account's playlists (`VL…` or its bare id), wherever it is in it.
    public func removeFromPlaylist(_ playlistID: String, videoID: String) async throws {
        guard auth != nil else { throw YTMError.signedOut }
        let body = Self.removeBody(playlistID: playlistID, videoID: videoID)
        try Self.check(try await call("browse/edit_playlist", body))
    }

    /// `browse/edit_playlist`'s remove by the song alone, no entry id: it goes wherever it is.
    static func removeBody(playlistID: String, videoID: String) -> [String: JSON] {
        let remove: JSON = ["action": "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", "removedVideoId": .string(videoID)]
        return ["playlistId": .string(String(playlistID.trimmingPrefix("VL"))), "actions": [remove]]
    }

    /// The playlists `get_add_to_playlist` ticks (`containsSelectedVideos` ALL), by bare id, wherever its
    /// options sit in the answer; nil when it lists none at all, which is no answer.
    static func holding(_ answer: JSON) -> Set<String>? {
        var options: [JSON] = []
        func find(_ value: JSON) {
            if let object = value.object {
                if let option = object["playlistAddToOptionRenderer"] { options.append(option) } else {
                    object.values.forEach(find)
                }
            } else {
                value.array.forEach(find)
            }
        }
        find(answer)
        guard !options.isEmpty else { return nil }
        return Set(options.filter { $0["containsSelectedVideos"].string == "ALL" }
            .compactMap { $0["playlistId"].string.map { String($0.trimmingPrefix("VL")) } })
    }

    /// `browse/edit_playlist`'s add, by the bare id. `DEDUPE_OPTION_CHECK` refuses a song the playlist
    /// has; `…_DROP_DUPLICATE` would skip it without a word, and `…_SKIP` skips the check and adds it twice.
    static func addBody(playlistID: String, videoID: String) -> [String: JSON] {
        let add: JSON = ["action": "ACTION_ADD_VIDEO", "addedVideoId": .string(videoID),
                         "dedupeOption": "DEDUPE_OPTION_CHECK"]
        return ["playlistId": .string(String(playlistID.trimmingPrefix("VL"))), "actions": [add]]
    }

    /// `playlist/create`'s body. YouTube Music fails on `<` and `>` in a title and takes no HTML in a
    /// description, so they go from both.
    static func createBody(title: String, description: String, privacy: PlaylistPrivacy,
                           videoIDs: [String]) -> [String: JSON] {
        let plain = { (text: String) in JSON.string(text.filter { $0 != "<" && $0 != ">" }) }
        var body: [String: JSON] = ["title": plain(title), "description": plain(description),
                                    "privacyStatus": .string(privacy.rawValue)]
        if !videoIDs.isEmpty { body["videoIds"] = .array(videoIDs.map(JSON.string)) }   // an empty one: none
        return body
    }

    /// Whether an add went in: `false` when it was refused with an offer to add the song anyway (the
    /// same add with `DEDUPE_OPTION_SKIP`, in a toast or a dialog, in any language), as for a song
    /// the playlist has. Any other refusal throws.
    static func added(_ answer: JSON) throws -> Bool {
        let refused = answer["status"].string.map { !$0.contains("SUCCEEDED") } ?? false
        let offer = (try? answer["actions"].data()).flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
        if refused && offer.contains("DEDUPE_OPTION_SKIP") { return false }
        try check(answer)
        return true
    }

    /// A change's answer says `STATUS_SUCCEEDED` when it was made.
    static func check(_ answer: JSON) throws {
        if let status = answer["status"].string, !status.contains("SUCCEEDED") { throw EditRefused(status: status) }
    }
}
