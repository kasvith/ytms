import AppKit
import Testing
import YTMKit
@testable import TestSupport
@testable import ytms

/// What people do, by clicking the window's own controls.
extension WindowTests {
    @Test func theSidebarGoesEverywhereAndBackComesBack() async throws {
        try await TestWindow.with(Self.small) { ytms in
            let pages = ["Explore", "Playlists", "Songs", "Liked Songs", "Albums", "Artists", "History", "Downloads"]
            for page in pages {
                try await ytms.press(page)
                #expect(try await ytms.title == page)
            }
            for page in pages.dropLast().reversed() {
                try await ytms.press("Back")
                #expect(try await ytms.title == page, "Back from the page after it")
            }
            try await ytms.press("Forward")
            #expect(try await ytms.title == "Playlists")
        }
    }

    @Test func aCardOpensItsPage() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.open("playlists")
            try await ytms.pageElements.control("Playlist 2").press()
            try await ytms.settle()
            #expect(FakeYouTube.asked.contains("browse VLPL2"))
            #expect(try await ytms.title == "The Hits: '70s")
            try await ytms.press("Back")
            #expect(try await ytms.title == "Playlists")
        }
    }

    /// Replies coming in crashed ytms 0.0.26: the thread was read while it was being changed.
    @Test func aCommentsRepliesOpenUnderIt() async throws {
        try await TestWindow.with(Self.small, signedIn: false) { _ in   // as the comments were recorded
            let comment = try #require(try await ytm.comments("comments").comments.first)
            let comments = SongComments()
            await comments.toggleReplies(comment)
            let thread = try #require(comments.threads[comment.id])
            #expect(thread.replies.map(\.author) == ["@listener1", "@listener2"])
            #expect(thread.continuation != nil && !thread.isLoading)
            await comments.moreReplies(comment.id)
            #expect(comments.threads[comment.id]?.replies == thread.replies, "the same two again are listed once")
        }
    }

    /// The button said the Top 10 was downloaded when none of it was.
    @Test func aTop10ThatFailedCanBeAskedForAgain() async throws {
        try await TestWindow.with(Self.small) { ytms in   // its download folder isn't there
            try await ytms.open("UC1")
            try await ytms.press("Download Top 10")
            _ = try await ytms.pageElements.control("Download Top 10")
            try await ytms.open("downloads")
            _ = try await ytms.pageElements.control("Queen — Top 10")
        }
    }

    /// A name under a card opens the artist and nothing else; the card itself still plays its song, or opens its album.
    @Test func aCardsArtistOpensTheirPage() async throws {
        try await TestWindow.with(Self.small, linksCards: true) { ytms in
            func asked(_ page: String) -> Int { FakeYouTube.asked.filter { $0.hasPrefix("browse " + page) }.count }
            try await ytms.press("Tamlyn Wessels", on: "explore")
            #expect(asked("UC") == 1 && ytms.player.current == nil, "the artist, and the song didn't play")
            try await ytms.press("Diep (Official Documentary), Tamlyn Wessels", on: "explore")
            #expect(asked("UC") == 1 && ytms.player.current?.title == "Diep (Official Documentary)")

            try await ytms.ask(["query": "queen"])
            let queen = try #require(try await ytms.pageElements.all.first { $0.role == "Button" && $0.label == "Queen" })
            #expect(queen.help == "Shows the artist")
            queen.press()
            try await ytms.settle()
            #expect(asked("UC") == 2 && asked("MPREb_") == 0, "the album's artist, not the album")
            try await ytms.ask(["query": "queen"])
            try await ytms.pageElements.control("Bohemian Rhapsody (The Original Soundtrack), Album • Queen").press()
            try await ytms.settle()
            #expect(asked("UC") == 2 && asked("MPREb_") == 1)
        }
    }

    /// The pick reaches the page at once (with a dot in the setting's name, it didn't).
    @Test func sortingPlaylistsOrdersTheCovers() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.open("playlists")
            @MainActor func covers() async throws -> [String] {
                try await ytms.pageElements.all.map { $0.label }.filter { $0.hasPrefix("Playlist ") }
            }
            let listed = try await covers()
            #expect(listed.count == 6)
            UserDefaults.standard.set("Z to A", forKey: "playlistsOrder")
            try await ytms.settle()
            #expect(try await covers() == listed.reversed())
        }
    }

    /// In the order picked last time, all of them come, however many pages they're on. (The pick itself is macOS's menu,
    /// which a test can't open.)
    @Test(arguments: ["albums", "artists"]) func theLibraryOpensInTheOrderPicked(page: String) async throws {
        var library = Self.small
        library.pageSize = 2
        try await TestWindow.with(library) { ytms in
            let name = page == "albums" ? "Album " : "Artist "
            @MainActor func cards() async throws -> [String] {
                try await ytms.open(page)
                return try await ytms.pageElements.all.filter { $0.role == "Button" && $0.label.hasPrefix(name) }.map { $0.label }
            }
            let saved = try await cards()
            #expect(saved.count == (page == "albums" ? library.albums : library.artists).count)
            try await ytms.open("downloads")
            let section: LibrarySection = page == "albums" ? .albums : .artists
            UserDefaults.standard.set("Z to A", forKey: "librarySort." + section.rawValue)
            #expect(try await cards() == saved.reversed())
        }
    }

    /// What a save did, with its Undo, is said over Now Playing too.
    @Test func undoIsThereInNowPlaying() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.press("Song 1", on: "songs")
            try await ytms.press("Open Now Playing")
            let song = try #require(ytms.player.current)
            ytms.account.saver.show(PlaylistChange(kind: .added, songs: [song], playlist: "Playlist 1"))
            _ = try await ytms.elements.control("Undo")
            #expect(try await !ytms.elements.all.contains { $0.label == "Liked Songs" }, "the sidebar is behind it")
        }
    }

    @Test func clickingASongPlaysTheListFromThere() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.press("Song 2", on: "songs")
            #expect(ytms.player.current?.videoID == "song2")
            #expect(ytms.player.queue.map(\.videoID) == ["song1", "song2", "song3", "song4", "song5"])
            try await ytms.press("Next")
            #expect(ytms.player.current?.videoID == "song3")
            _ = try await ytms.elements.control("Song 3, Artist 1")   // the bar says what's playing
            try await ytms.ask(["upNext": true])
            let upNext = try await ytms.elements.all.map { $0.label }
            #expect(upNext.contains { $0.hasPrefix("Song 5") })
        }
    }

    /// Each of a song's artists, and its album, open their page. With Keyboard navigation on they're links from the start.
    @Test func aRowsNamesOpenTheirPages() async throws {
        try await TestWindow.with(Self.duets, tabsEverywhere: true) { ytms in
            for (name, page) in [("Artist 2", "UCArtist 2"), ("Guest 2", "UCGuest 2"), ("Album", "MPREb_Album")] {
                try await ytms.press(name, on: "liked")
                #expect(FakeYouTube.asked.contains("browse " + page))
            }
        }
    }

    /// The row under the pointer has its "…", and its names are links; one that scrolled away under it isn't still marked
    /// when it comes back.
    @Test(.enabled("this macOS doesn't hear the pretend pointer") { await PretendPointer.isHeard() },
          arguments: [false, true]) func aRowPointedAtShowsWhatItOffers(tabsEverywhere: Bool) async throws {
        try await TestWindow.with(Self.duets, tabsEverywhere: tabsEverywhere) { ytms in
            @MainActor func shown(_ role: String, _ name: String = "") async throws -> [String] {
                try await ytms.pageElements.all.filter { $0.role == role && $0.label.hasPrefix(name) }.map { $0.label }
            }
            try await ytms.open("liked")
            let links = try await shown("Button", "Artist "), menus = try await shown("MenuButton").count
            #expect(links.isEmpty == !tabsEverywhere, "without it only text, for speed")
            try await ytms.point(at: ytms.pageElements.control("Song 2"))
            #expect(try await shown("Button", "Artist ") == (tabsEverywhere ? links : ["Artist 2"]),
                    "\(ytms.pointerNews)")
            #expect(try await shown("Button", "Guest ").contains("Guest 2"))
            #expect(try await shown("MenuButton").count == menus + 1, "the row's …")

            let page = try #require(ytms.page)
            try await ytms.scroll(page, to: 1)
            try await ytms.point(at: nil)
            try await ytms.scroll(page, to: 0)
            #expect(try await shown("MenuButton").count == menus)
            try await ytms.press("Guest 2")
            #expect(FakeYouTube.asked.contains("browse UCGuest 2"))
        }
    }

    /// 200 liked songs of two artists each, "Artist 2, Guest 2", every name with a page.
    private static let duets: FakeYouTube.Library = {
        var made = library(of: 200)
        made.liked = made.songs.enumerated().map { n, song in
            var song = song
            (song.artist, song.links) = ("Artist \(n + 1), Guest \(n + 1)", true)
            return song
        }
        return made
    }()

    /// Under the playing song, each artist and the album open their own page, from the bar and from Now Playing, which
    /// steps aside for it. A name YouTube Music doesn't link is text.
    @Test(arguments: [PlayerStyle.bar, .sidebar]) func theSongsArtistsAndAlbumOpenTheirPages(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, player: style) { ytms in
            let song = QueueItem(videoID: "song1", title: "Song 1", artist: "Artist A, Artist B, Artist C",
                                 artists: [BrowseLink(name: "Artist A", browseID: "UCartistA"),
                                           BrowseLink(name: "Artist B", browseID: "UCartistB"),
                                           BrowseLink(name: "Artist C", browseID: nil)],
                                 artistID: "UCartistA", albumID: "MPREb_albumOne", album: "Album One")
            ytms.player.play([song])
            try await ytms.settle()
            #expect(try await !ytms.elements.all.contains { $0.label == "Artist C" && $0.role == "Button" })
            #expect(try await ytms.elements.control("Artist B").help == "Shows the artist")
            #expect(try await ytms.elements.control("Album One").help == "Shows the album")
            #expect(NowPlayingByline.line(song) == "Artist A, Artist B, Artist C • Album One")

            for (name, asked) in [("Artist B", "browse UCartistB"), ("Album One", "browse MPREb_albumOne")] {
                try await ytms.press(name)
                #expect(FakeYouTube.asked.contains(asked), "from the bar")
            }

            #expect(!FakeYouTube.asked.contains("browse UCartistA"))
            try await ytms.press("Open Now Playing")
            try await ytms.press("Artist A")
            #expect(FakeYouTube.asked.contains("browse UCartistA"), "from Now Playing")
            #expect(try await ytms.elements.all.contains { $0.label == "Liked Songs" }, "Now Playing stepped aside")
        }
    }

    /// The tooltip for a title or a line cut short: a panel that never takes a click or the focus, just above the view
    /// it's for, and on screen whatever the view's place.
    @Test func theTooltipSitsAboveItsViewOnScreen() {
        let panel = TooltipPanel.makePanel()
        #expect(!panel.canBecomeKey && !panel.canBecomeMain && panel.ignoresMouseEvents)
        let (margin, gap) = (TooltipPanel.margin, TooltipPanel.gap)
        let screen = NSRect(x: 0, y: 0, width: 1000, height: 800)
        let size = CGSize(width: 200 + 2 * margin, height: 40 + 2 * margin)   // the card, and room for its shadow
        func card(over box: NSRect) -> NSRect {
            TooltipPanel.frame(size, over: box, on: screen).insetBy(dx: margin, dy: margin)
        }
        #expect(card(over: NSRect(x: 100, y: 100, width: 300, height: 40)) == NSRect(x: 100, y: 140 + gap, width: 200,
                                                                                    height: 40), "just above it")
        #expect(card(over: NSRect(x: 900, y: 100, width: 80, height: 40)).maxX == 996, "not off the right edge")
        #expect(card(over: NSRect(x: 100, y: 760, width: 300, height: 30)).maxY == 760 - gap,
                "below it, with no room above")
    }

    /// Each click goes on to the next: off, all, one, off. In the bar and in Now Playing, which say so.
    @Test func repeatGoesRoundItsThreeStates() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.press("Song 1", on: "songs")
            for nowPlaying in [false, true] {
                if nowPlaying { try await ytms.press("Open Now Playing") }
                #expect(try await ytms.elements.control("Repeat").value == "Off")
                for repeats in [Repeat.all, .one, .off] {
                    try await ytms.press("Repeat")
                    #expect(ytms.player.repeats == repeats)
                    #expect(try await ytms.elements.control("Repeat").value == repeats.name)
                }
            }
        }
    }

    @Test func likeFillsAtOnceAndReachesYouTube() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.press("Song 1", on: "songs")   // not among the liked ones
            #expect(!ytms.account.likedIDs.contains("song1"))
            try await ytms.press("Like")
            #expect(ytms.account.likedIDs.contains("song1"))
            #expect(FakeYouTube.asked.contains("like/like song1"))
            try await ytms.press("Remove from Liked Songs")
            #expect(!ytms.account.likedIDs.contains("song1"))
        }
    }

    /// A playlist YouTube Music lists on two pages shows once: twice, it left a blank row.
    @Test func aPlaylistListedTwiceShowsOnce() async throws {
        var library = Self.small
        library.playlists.append(library.playlists[0])
        library.pageSize = 3
        try await TestWindow.with(library) { ytms in
            let rows = try await ytms.elements.all.filter { $0.role == "Button" && $0.label == "Playlist 1" }
            #expect(rows.count == 1)
            #expect(ytms.account.playlists.count == 6)
        }
    }

    /// A page opens with what it had last time and loads it again behind it. Scrolled down by then, it stays there.
    @Test(arguments: libraryPages) func reloadingKeepsThePlace(page: String) async throws {
        var library = Self.library(of: 300)
        library.pageSize = 50
        try await TestWindow.with(library) { ytms in
            try await ytms.open(page)
            try await ytms.open("downloads")
            NotificationCenter.default.post(name: .devUI, object: nil, userInfo: ["page": page])
            ytms.window.layoutIfNeeded()
            let view = try #require(ytms.page)
            try await unlessStuck("\(page) shows what it had") {
                while (view.documentView?.frame.height ?? 0) < 3000 {
                    try await Task.sleep(for: .milliseconds(1))
                    ytms.window.layoutIfNeeded()
                }
            }
            try await ytms.scroll(view, to: 0.8)
            let hidden = (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height
            #expect(view.contentView.bounds.minY > hidden * 0.7, "it jumped up")
        }
    }
}
