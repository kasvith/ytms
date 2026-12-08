import Foundation
import Testing
@testable import YTMKit

/// Adding a song to a playlist and making one. The bodies are built apart so they can be checked
/// here; the answers are hand-made minimal shapes, since recording real ones writes to an account.
@Suite struct PlaylistEdits {
    /// The library's own playlists carry Edit playlist in their menu (`library_playlists`: menu items
    /// as sent, scrubbed and cut to that one); a saved playlist and Liked Music don't.
    @Test func ownPlaylistsAreEditable() throws {
        let page = Pages.library(try fixture("library_playlists"))
        let editable = page.items.compactMap { item -> Bool? in if case .playlist(let p) = item { p.isEditable } else { nil } }
        #expect(editable == [false, true, false], "Liked Music, Playlist One (mine), Playlist Two (saved)")
    }

    @Test func addBody() {
        let body = YTMClient.addBody(playlistID: "VLPLabc", videoID: "vid1")
        #expect(JSON.object(body) == [
            "playlistId": "PLabc",
            "actions": [["action": "ACTION_ADD_VIDEO", "addedVideoId": "vid1", "dedupeOption": "DEDUPE_OPTION_CHECK"]],
        ], "no VL; YouTube Music checks for the song, so it's never added twice")
        #expect(YTMClient.addBody(playlistID: "PLabc", videoID: "vid1")["playlistId"] == "PLabc")
    }

    @Test func createBody() {
        let body = YTMClient.createBody(title: "Road <trip>", description: "For <b>driving</b>", privacy: .unlisted,
                                        videoIDs: ["vid1"])
        #expect(JSON.object(body) == [
            "title": "Road trip", "description": "For bdriving/b", "privacyStatus": "UNLISTED", "videoIds": ["vid1"],
        ], "< and > dropped: YouTube Music fails on them")
        #expect(YTMClient.createBody(title: "Empty", description: "", privacy: .private, videoIDs: [])["videoIds"] == nil)
    }

    @Test func addAnswers() throws {
        #expect(try YTMClient.added(["status": "STATUS_SUCCEEDED"]))
        // Refused, offering the same add with the check skipped: the song is there already.
        let skip: JSON = ["playlistEditEndpoint": ["actions": [
            ["action": "ACTION_ADD_VIDEO", "addedVideoId": "vid1", "dedupeOption": "DEDUPE_OPTION_SKIP"],
        ]]]
        let toast: JSON = ["status": "STATUS_FAILED", "actions": [["addToToastAction": ["item": [
            "notificationActionRenderer": ["actionButton": ["buttonRenderer": ["command": skip]]],
        ]]]]]
        #expect(try YTMClient.added(toast) == false)
        #expect(throws: EditRefused(status: "STATUS_FAILED")) { try YTMClient.added(["status": "STATUS_FAILED"]) }
    }

    @Test func removeBody() {
        #expect(JSON.object(YTMClient.removeBody(playlistID: "VLPLabc", videoID: "vid1")) == [
            "playlistId": "PLabc",
            "actions": [["action": "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", "removedVideoId": "vid1"]],
        ], "by the song alone: no entry id needed")
    }

    /// youtube.com's Save to playlist: every playlist, ticked or not, nested where the dialog puts them.
    @Test func playlistsHoldingTheSong() {
        let option = { (id: String, has: String) -> JSON in
            ["playlistAddToOptionRenderer": ["playlistId": .string(id), "containsSelectedVideos": .string(has)]]
        }
        let answer: JSON = ["contents": [["addToPlaylistRenderer": ["playlists": [
            option("PLa", "ALL"), option("VLPLb", "ALL"), option("PLc", "NONE"),
        ]]]]]
        #expect(YTMClient.holding(answer) == ["PLa", "PLb"], "ticked ones, without VL")
        #expect(YTMClient.holding(["contents": [["addToPlaylistRenderer": ["playlists": [option("PLc", "NONE")]]]]]) == [])
        #expect(YTMClient.holding(["contents": []]) == nil, "no playlists listed: no answer, not none")
    }

    @Test func createAnswers() throws {
        try YTMClient.check(["status": "STATUS_SUCCEEDED", "playlistId": "PLnew"])
        #expect(throws: EditRefused(status: "STATUS_FAILED")) { try YTMClient.check(["status": "STATUS_FAILED"]) }
    }
}
