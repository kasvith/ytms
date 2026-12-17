import Foundation
import Testing
@testable import YTMKit
@testable import ytms

/// One thing in or out of the library: at once, without the whole library again, and back where it was.
@MainActor struct LibraryChangeTests {
    private func song(_ id: String) -> ShelfItem {
        .track(Track(videoID: id, title: id, artists: [BrowseLink(name: "Marsh", browseID: "UC1")],
                     album: BrowseLink(name: "Home", browseID: "MPREb_1"), duration: nil, thumbnails: [],
                     isExplicit: false))
    }

    @Test func outAndBackWhereItWas() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let index = LibraryIndex(root: folder), me = Identity(account: "a")
        #expect(index.set(song("a"), in: .songs, true) == nil, "nothing loaded: nothing to show it in")
        await index.restore(me, restricted: false)
        index.replace(.songs, with: ["a", "b", "c"].map(song))
        index.set(song("new"), in: .songs, true)
        #expect(index.sections[.songs]?.map(\.id) == ["tnew", "ta", "tb", "tc"])
        #expect(index.savedDates["tnew"] != nil && index.savedDates["tb"] == nil)

        let place = try #require(index.set(song("b"), in: .songs, false))
        #expect(!index.savedIDs.contains("tb"))
        #expect(index.set(song("b"), in: .songs, false) == nil, "already out")
        index.set(place.item, in: .songs, true, at: place)
        #expect(index.sections[.songs]?.map(\.id) == ["tnew", "ta", "tb", "tc"])
        #expect(index.savedDates["tb"] == nil, "put back isn't saved today")

        await index.restore(me, restricted: false)   // written behind it, and read again in the same queue
        #expect(index.sections[.songs]?.map(\.id) == ["tnew", "ta", "tb", "tc"])
        #expect(index.savedDates["tnew"] != nil)
    }

    @Test func whatTheBannerSays() {
        let artist = ShelfItem.artist(ArtistCard(browseID: "UC1", name: "Marsh", subtitle: "", thumbnails: []))
        #expect(PlaylistChange(library: song("a"), false).announcement == "Removed from Library")
        #expect(PlaylistChange(library: song("a"), true).announcement == "Added to Library")
        #expect(PlaylistChange(library: artist, false).announcement == "Unsubscribed from Marsh")
        #expect(PlaylistChange(library: artist, true).canUndo)
    }

    @Test func aSongKnowsItsAlbum() {
        #expect(song("a").track?.albumItem?.id == "aMPREb_1")
        #expect(song("a").track?.artists.first?.artistItem?.id == "rUC1")
    }
}
