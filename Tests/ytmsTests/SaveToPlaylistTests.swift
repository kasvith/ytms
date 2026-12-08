import Testing
import YTMKit
@testable import ytms

struct SaveToPlaylistTests {
    private func card(_ id: String, _ subtitle: String = "") -> PlaylistCard {
        PlaylistCard(browseID: "VL" + id, title: id, subtitle: subtitle, thumbnails: [], isEditable: true)
    }

    /// The one used last goes first, once; ten are kept.
    @Test func recentsNewestFirst() {
        var recents = RecentPlaylists()
        for id in ["VLa", "VLb", "VLc", "VLa"] { recents.use(id) }
        #expect(recents.ids == ["VLa", "VLc", "VLb"])
        for n in 0..<20 { recents.use("VL\(n)") }
        #expect(recents.ids.count == RecentPlaylists.kept)
        #expect(recents.ids.first == "VL19")
    }

    /// Up to three of the account's own, most recent first; the rest in YouTube Music's order. One that's
    /// gone (deleted, or not the account's) is skipped and the next takes its place.
    @Test func recentThenTheRest() {
        let own = ["a", "b", "c", "d", "e"].map { card($0) }
        let (recent, rest) = RecentPlaylists(["VLd", "VLgone", "VLb", "VLe", "VLa"]).split(own)
        #expect(recent.map(\.title) == ["d", "b", "e"])
        #expect(rest.map(\.title) == ["a", "c"])
        let (none, all) = RecentPlaylists().split(own)
        #expect(none.isEmpty && all == own)
    }

    /// No answer from YouTube yet: no checkmarks. Its answer lags behind an edit made here, so the edit wins.
    @Test func editsOverYouTubesAnswer() {
        var held = PlaylistHoldings()
        #expect(!held.holds("PLa"))
        held.edits["PLa"] = true
        #expect(held.holds("PLa"), "added here, before YouTube answers")
        held.youTube = ["PLb"]
        #expect(held.holds("PLa"), "YouTube hasn't caught up with the add")
        #expect(held.holds("PLb"))
        held.edits["PLb"] = false
        #expect(!held.holds("PLb"), "taken out here")
        #expect(!held.holds("PLc"))
    }

    @Test func songCountFromTheSubtitle() {
        #expect(card("a", "Owner One • 10 songs").songCount == 10)
        #expect(card("a", "Owner One • 1 song").songCount == 1)
        #expect(card("a", "Owner One • 1,234 songs").songCount == 1234)
        #expect(card("a", "Owner One").songCount == nil)
        #expect(card("PLx").playlistID == "PLx", "without VL")
    }
}
