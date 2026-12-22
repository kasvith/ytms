import AppKit
import SwiftUI
import Testing
@testable import YTMKit
@testable import ytms

/// The line under a card's title, its artists' names links: it reads as it did when it was only text, whatever
/// YouTube Music lists.
@MainActor struct CardBylineTests {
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

    private func text(_ name: String) -> BrowseLink { BrowseLink(name: name, browseID: nil) }

    @Test func onlyTheArtistOfAnAlbumIsALink() {
        #expect(CardByline.parts(of: album("Album • Queen • 1975", [queen]))
                == [text("Album • "), queen, text(" • 1975")])
        #expect(CardByline.parts(of: album("Queen · 1975", [queen])) == [queen, text(" · 1975")], "the Library's")
    }

    @Test func eachArtistOfASongIsALinkButOneWithoutAPage() {
        let abba = BrowseLink(name: "ABBA", browseID: "UCabba")
        #expect(CardByline.parts(of: song([queen, text("Nobody"), abba]))
                == [queen, text(", Nobody, "), abba])
    }

    /// A name that's also the start of another word, or of another artist's name.
    @Test func onlyAWholeNameIsALink() {
        let al = BrowseLink(name: "Al", browseID: "UCal")
        #expect(CardByline.parts(of: album("Album • Al • 1975", [al])) == [text("Album • "), al, text(" • 1975")])
        #expect(CardByline.parts(of: album("Album • Alma • 1975", [al])).isEmpty)
    }

    /// A name the line doesn't have is left out; the others are still links, and no text is lost.
    @Test func aNameTheLineLacksChangesNothing() {
        let missing = BrowseLink(name: "Someone", browseID: "UCsomeone")
        let item = album("Album • Queen & Björk • 1975", [missing, queen, BrowseLink(name: "Björk", browseID: "UCb")])
        let parts = CardByline.parts(of: item)
        #expect(parts.map(\.name).joined() == item.subtitle)
        #expect(parts.compactMap(\.browseID) == ["UCqueen", "UCb"])
    }

    @Test func aLineWithNothingToLinkHasNoParts() {
        let playlist = PlaylistCard(browseID: "VLPL1", title: "P", subtitle: "Queen • 5 songs", thumbnails: [])
        let artist = ArtistCard(browseID: "UCqueen", name: "Queen", subtitle: "Artist", thumbnails: [])
        #expect(CardByline.parts(of: song([queen], note: "11K views • Nov 26")).isEmpty, "an episode's plays and day")
        #expect(CardByline.parts(of: song([text("Nobody")])).isEmpty)
        #expect(CardByline.parts(of: album("Album • 1975", [])).isEmpty)
        #expect(CardByline.parts(of: .playlist(playlist)).isEmpty && CardByline.parts(of: .artist(artist)).isEmpty)
    }

    /// An episode's "artist" is its show, a page of songs; a downloaded one that YouTube doesn't know is in Downloads.
    @Test func aNameOpensThePageItHas() {
        #expect(CardByline.item(for: queen)?.page == .artist("UCqueen"))
        #expect(CardByline.item(for: BrowseLink(name: "Show", browseID: "MPSPshow"))?.page == .collection("MPSPshow"))
        #expect(CardByline.item(for: BrowseLink(name: "Q", browseID: DownloadID.artist + "Q"))?.page == .downloads)
        #expect(CardByline.item(for: text("Nobody")) == nil)
    }

    // MARK: Cut short

    /// The card's text as it shows and whole, 165 pt wide: what the tooltip goes by.
    private func isCut(_ item: ShelfItem, aspectRatio: CGFloat = 1) -> Bool {
        func size(_ view: some View) -> CGSize {
            NSHostingController(rootView: view.frame(width: 165)).sizeThatFits(in: CGSize(width: 165, height: 1000))
        }
        let lines = CardView(item: item, aspectRatio: aspectRatio).titleLines
        return TooltipPanel.isCut(whole: size(CardText(item: item, whole: true)),
                                  shown: size(CardText(item: item, titleLines: lines, open: { _ in })))
    }

    @Test func aTitleOrALineTooLongIsCutShort() {
        let long = "Letters from the Long Way Home, Live at the Harbour"
        #expect(!isCut(song([queen], title: "Short")))
        #expect(isCut(song([queen], title: long)), "the title")
        #expect(isCut(song([BrowseLink(name: long, browseID: "UC1")])), "a link")
        #expect(isCut(song([], title: "Short", note: long)), "text")
        #expect(isCut(song([queen, queen, queen, queen, queen, queen, queen])), "the last of many names")
    }

    /// A wide card's title has two lines.
    @Test func aWideCardsTitleIsCutShortAfterItsSecondLine() {
        let two = "Letters from the Long Way Home"
        #expect(isCut(song([queen], title: two)))
        #expect(!isCut(song([queen], title: two), aspectRatio: 16 / 9))
        #expect(isCut(song([queen], title: two + ", the whole of the evening"), aspectRatio: 16 / 9))
    }

    @Test func aRoundingErrorIsNotACut() {
        let shown = CGSize(width: 100, height: 30)
        #expect(!TooltipPanel.isCut(whole: shown, shown: shown))
        #expect(!TooltipPanel.isCut(whole: CGSize(width: 100.5, height: 30.5), shown: shown))
        #expect(TooltipPanel.isCut(whole: CGSize(width: 101, height: 30), shown: shown))
        #expect(TooltipPanel.isCut(whole: CGSize(width: 100, height: 46), shown: shown))
    }
}
