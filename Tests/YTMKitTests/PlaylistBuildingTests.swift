import Foundation
import Testing
@testable import YTMKit

/// Shaping the account's own playlists. As in `PlaylistEdits`, the bodies are checked here and the answers are
/// minimal hand-made shapes (from live ones, read but not kept: they are the account's).
@Suite struct PlaylistBuilding {
    /// A block moved before an entry goes in its order; to the end, it has no successor.
    @Test func moveBody() {
        let moves = [PlaylistMove(entry: "s1", before: "s9"), PlaylistMove(entry: "s2", before: "s9")]
        let before = YTMClient.moveBody(playlistID: "VLPLabc", moves: moves)
        #expect(JSON.object(before) == [
            "playlistId": "PLabc",
            "actions": [
                ["action": "ACTION_MOVE_VIDEO_BEFORE", "setVideoId": "s1", "movedSetVideoIdSuccessor": "s9"],
                ["action": "ACTION_MOVE_VIDEO_BEFORE", "setVideoId": "s2", "movedSetVideoIdSuccessor": "s9"],
            ],
        ])
        #expect(YTMClient.moveBody(playlistID: "PLabc", moves: [PlaylistMove(entry: "s1", before: nil)])["actions"]
                == [["action": "ACTION_MOVE_VIDEO_BEFORE", "setVideoId": "s1"]])
    }

    /// The moves that reorder a playlist, played out one by one, give the new order, and few of them.
    @Test(arguments: [
        ("ABCDE", "ACEBD", 2),   // two rows dragged to the end
        ("ABCDE", "BACDE", 1),   // one row up
        ("ABCDE", "ABCDE", 0),   // nowhere
        ("ABCDE", "EDCBA", 4),   // sorted the other way
        ("ABCDE", "DABCE", 1),   // one row to the top
        ("ABCDE", "BCDEA", 1),   // the top row to the bottom
        ("ABCDEF", "ADEBCF", 2), // a block of two down
    ])
    func moves(old: String, new: String, count: Int) {
        let (old, new) = (old.map(String.init), new.map(String.init))
        let moves = YTMClient.moves(from: old, to: new)
        var order = old
        for move in moves {
            order.removeAll { $0 == move.entry }
            order.insert(move.entry, at: move.before.flatMap { order.firstIndex(of: $0) } ?? order.endIndex)
        }
        #expect(order == new)
        #expect(moves.count == count)
    }

    /// An entry goes by its id, so a song in twice loses only that one; a song without one goes wherever it is.
    @Test func removeEntriesBody() {
        var listed = Track(videoID: "v1", title: "", artists: [], album: nil, duration: nil, thumbnails: [],
                           isExplicit: false)
        listed.setVideoID = "s1"
        let bare = Track(videoID: "v2", title: "", artists: [], album: nil, duration: nil, thumbnails: [],
                         isExplicit: false)
        #expect(YTMClient.removeEntriesBody(playlistID: "PLabc", songs: [listed, bare])["actions"] == [
            ["action": "ACTION_REMOVE_VIDEO", "removedVideoId": "v1", "setVideoId": "s1"],
            ["action": "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", "removedVideoId": "v2"],
        ])
    }

    /// Only what's given changes; `<` and `>` go, as when making one.
    @Test func editBody() {
        #expect(YTMClient.editBody(playlistID: "PLabc", title: "Night <Drive>", description: nil, privacy: nil)
                == ["playlistId": "PLabc", "actions": [["action": "ACTION_SET_PLAYLIST_NAME", "playlistName": "Night Drive"]]])
        #expect(YTMClient.editBody(playlistID: "PLabc", title: nil, description: "", privacy: .unlisted)["actions"] == [
            ["action": "ACTION_SET_PLAYLIST_DESCRIPTION", "playlistDescription": ""],
            ["action": "ACTION_SET_PLAYLIST_PRIVACY", "playlistPrivacy": "UNLISTED"],
        ])
    }

    /// A move or remove that doesn't say it was made is refused: nothing reloads to show it wasn't.
    @Test func confirm() {
        #expect(throws: Never.self) { try YTMClient.confirm(["status": "STATUS_SUCCEEDED"]) }
        #expect(throws: EditRefused.self) { try YTMClient.confirm([:]) }
        #expect(throws: EditRefused.self) { try YTMClient.confirm(["status": "STATUS_FAILED"]) }
    }

    /// The account's own playlist has an edit header: who sees it, its description, and its suggestions' token.
    @Test func ownPlaylistPage() throws {
        let page = try #require(Pages.collection(try JSON(data: Data(#"""
        {"contents": {"twoColumnBrowseResultsRenderer": {
          "tabs": [{"tabRenderer": {"content": {"sectionListRenderer": {"contents": [
            {"musicEditablePlaylistDetailHeaderRenderer": {
              "header": {"musicResponsiveHeaderRenderer": {"title": {"runs": [{"text": "Night Drive"}]}}},
              "editHeader": {"musicPlaylistEditHeaderRenderer": {
                "privacy": "UNLISTED", "description": {"runs": [{"text": "After dark"}]}}}}}]}}}}],
          "secondaryContents": {"sectionListRenderer": {"contents": [{"musicPlaylistShelfRenderer": {
            "header": {"musicSideAlignedItemRenderer": {"startItems": [{"sortFilterSubMenuRenderer": {
              "subMenuItems": [
                {"title": "Manual ordering", "selected": true, "serviceEndpoint": {"playlistEditEndpoint": {
                  "playlistId": "PLabc", "params": "CAE%3D",
                  "actions": [{"action": "ACTION_SET_PLAYLIST_VIDEO_ORDER", "playlistVideoOrder": 0}]}}},
                {"title": "Newest first", "selected": false, "serviceEndpoint": {"playlistEditEndpoint": {
                  "playlistId": "PLabc", "params": "CAE%3D",
                  "actions": [{"action": "ACTION_SET_PLAYLIST_VIDEO_ORDER", "playlistVideoOrder": 1}]}}},
                {"title": "Title", "selected": false, "serviceEndpoint": {"playlistEditEndpoint": {
                  "playlistId": "PLabc",
                  "actions": [{"action": "ACTION_SET_PLAYLIST_DYNAMIC_SORT_PREFERENCE",
                               "playlistDynamicSortPreference": 1}]}}}]}}]}}}}],
            "continuations": [{"nextContinuationData": {"continuation": "SUGGESTIONS"}}]}}}}}
        """#.utf8)), browseID: "VLPLabc"))
        #expect(page.title == "Night Drive")
        #expect(page.isEditable && page.privacy == .unlisted && page.description == "After dark")
        #expect(page.suggestions == "SUGGESTIONS")
        #expect(page.sorts.map(\.title) == ["Manual ordering", "Newest first", "Title"])
        #expect(page.sorts.map(\.isSelected) == [true, false, false] && page.sorts.map(\.isManual) == [true, false, false])
        #expect(page.sorts[2].edit["actions"]?[0]["playlistDynamicSortPreference"].int == 1)
    }

    /// Suggestions come first in the page's second column, then on their own after each Refresh.
    @Test func suggestions() throws {
        let row = #"""
        {"musicResponsiveListItemRenderer": {"flexColumns": [
          {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": "Samothraki"}]}}}],
         "playlistItemData": {"videoId": "v1"}}}
        """#
        let refresh = #"[{"reloadContinuationData": {"continuation": "NEXT"}}]"#
        let first = Pages.suggestions(try JSON(data: Data(#"""
        {"continuationContents": {"sectionListContinuation": {"contents": [
          {"musicShelfRenderer": {"contents": [\#(row)], "continuations": \#(refresh)}}]}}}
        """#.utf8)))
        #expect(first.tracks.map(\.title) == ["Samothraki"] && first.refresh == "NEXT")
        let again = Pages.suggestions(try JSON(data: Data(#"""
        {"continuationContents": {"musicShelfContinuation": {"contents": [\#(row)], "continuations": \#(refresh)}}}
        """#.utf8)))
        #expect(again.tracks.map(\.videoID) == ["v1"] && again.refresh == "NEXT")
    }
}
