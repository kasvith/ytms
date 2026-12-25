import Testing
import YTMKit
@testable import ytms

/// The line under a card's title, its artists' names links: it reads as it did when it was only text, whatever
/// YouTube Music lists.
struct NamePartsTests {
    private let queen = BrowseLink(name: "Queen", browseID: "UCqueen")

    private func album(_ subtitle: String, _ artists: [BrowseLink]) -> ShelfItem {
        .album(AlbumCard(browseID: "MPREb_1", title: "T", subtitle: subtitle, artists: artists, thumbnails: [],
                         isExplicit: false))
    }

    private func song(_ artists: [BrowseLink], title: String = "T", note: String? = nil) -> ShelfItem {
        var track = Track(videoID: "v", title: title, artists: artists, album: nil, duration: nil, thumbnails: [],
                          isExplicit: false)
        track.note = note
        return .track(track)
    }

    private func text(_ text: String) -> NamePart { NamePart(text: text) }
    private func link(_ artist: BrowseLink) -> NamePart { NamePart(text: artist.name, item: artist.artistItem) }

    @Test func onlyTheArtistOfAnAlbumIsALink() {
        #expect(album("Album • Queen • 1975", [queen]).nameParts == [text("Album • "), link(queen), text(" • 1975")])
        #expect(album("Queen · 1975", [queen]).nameParts == [link(queen), text(" · 1975")], "the Library's")
    }

    @Test func eachArtistOfASongIsALinkButOneWithoutAPage() {
        let abba = BrowseLink(name: "ABBA", browseID: "UCabba")
        #expect(song([queen, BrowseLink(name: "Nobody", browseID: nil), abba]).nameParts
                == [link(queen), text(", "), text("Nobody"), text(", "), link(abba)])
    }

    /// A name that's also the start of another word, or of another artist's name.
    @Test func onlyAWholeNameIsALink() {
        let al = BrowseLink(name: "Al", browseID: "UCal")
        #expect(album("Album • Al • 1975", [al]).nameParts == [text("Album • "), link(al), text(" • 1975")])
        #expect(album("Album • Alma • 1975", [al]).nameParts == [text("Album • Alma • 1975")])
    }

    /// A name the line doesn't have is left out; the others are still links, and no text is lost.
    @Test func aNameTheLineLacksChangesNothing() {
        let missing = BrowseLink(name: "Someone", browseID: "UCsomeone")
        let item = album("Album • Queen & Björk • 1975", [missing, queen, BrowseLink(name: "Björk", browseID: "UCb")])
        #expect(item.nameParts.map(\.text).joined() == item.subtitle)
        #expect(item.nameParts.compactMap { $0.item?.title } == ["Queen", "Björk"])
    }

    @Test func aLineWithNothingToOpenIsOnlyText() {
        let playlist = PlaylistCard(browseID: "VLPL1", title: "P", subtitle: "Queen • 5 songs", thumbnails: [])
        let artist = ArtistCard(browseID: "UCqueen", name: "Queen", subtitle: "Artist", thumbnails: [])
        let episode = song([queen], note: "11K views • Nov 26")
        for item in [episode, album("Album • 1975", []), .playlist(playlist), .artist(artist)] {
            #expect(item.nameParts == [text(item.subtitle)])
        }
    }

    /// Under the playing song. A music video has no album; a song in Downloads knows neither its artist's page nor its
    /// album's name.
    @Test func theAlbumFollowsTheArtists() {
        let album = BrowseLink(name: "A Night at the Opera", browseID: "MPREb_opera")
        func line(_ artists: [BrowseLink], _ album: BrowseLink?) -> [NamePart] {
            QueueItem(Track(videoID: "v", title: "T", artists: artists, album: album, duration: nil, thumbnails: [],
                            isExplicit: false)).nameParts
        }
        #expect(line([queen], album).map(\.text) == ["Queen", " • ", "A Night at the Opera"])
        #expect(line([queen], album).map { $0.item?.page } == [.artist("UCqueen"), nil, .collection("MPREb_opera")])
        #expect(line([], album).map(\.text) == ["A Night at the Opera"])
        #expect(line([queen], nil) == [link(queen)])
        #expect(QueueItem(videoID: "v", title: "T", artist: "Queen", albumID: "MPREb_opera").nameParts == [text("Queen")])
    }

    /// An episode's "artist" is its podcast, a page of episodes; a downloaded artist that YouTube doesn't know is in
    /// Downloads.
    @Test func aNameOpensThePageItHas() {
        func page(_ id: String?) -> SidebarItem? { [BrowseLink(name: "N", browseID: id)].nameParts.first?.item?.page }
        #expect(page("UCqueen") == .artist("UCqueen"))
        #expect(page("MPSPshow") == .collection("MPSPshow"))
        #expect(page(DownloadID.artist + "Q") == .downloads)
        #expect(page(nil) == nil)
    }
}
