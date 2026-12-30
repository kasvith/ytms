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
    /// The names are links once the pointer has been on the card.
    @Test(.enabled("this macOS doesn't hear the pretend pointer") { await PretendPointer.isHeard() },
          arguments: [false, true]) func aCardsArtistOpensTheirPage(tabsEverywhere: Bool) async throws {
        let size = NSSize(width: 1280, height: 1200)
        try await TestWindow.with(Self.small, size: size, tabsEverywhere: tabsEverywhere) { ytms in
            func asked(_ page: String) -> Int { FakeYouTube.asked.filter { $0.hasPrefix("browse " + page) }.count }
            let song = "Diep (Official Documentary), Tamlyn Wessels"
            try await ytms.open("explore")
            #expect(try await !ytms.pageElements.all.contains { $0.label == "Tamlyn Wessels" }, "not made with every card")
            try await ytms.point(at: ytms.pageElements.control(song))
            #expect(try await ytms.pageElements.all.contains { $0.label == "Tamlyn Wessels" }, "\(ytms.pointerNews)")
            try await ytms.pageElements.control("Tamlyn Wessels").press()
            try await ytms.settle()
            #expect(asked("UC") == 1 && ytms.player.current == nil, "the artist, and the song didn't play")
            try await ytms.press(song, on: "explore")
            #expect(asked("UC") == 1 && ytms.player.current?.title == "Diep (Official Documentary)")

            let album = "Bohemian Rhapsody (The Original Soundtrack), Album • Queen"
            try await ytms.ask(["query": "queen"])
            try await ytms.point(at: ytms.pageElements.control(album))
            let queen = try #require(try await ytms.pageElements.all.first { $0.role == "Button" && $0.label == "Queen" })
            #expect(queen.help == "Shows the artist")
            queen.press()
            try await ytms.settle()
            #expect(asked("UC") == 2 && asked("MPREb_") == 0, "the album's artist, not the album")
            try await ytms.ask(["query": "queen"])
            try await ytms.pageElements.control(album).press()
            try await ytms.settle()
            #expect(asked("UC") == 2 && asked("MPREb_") == 1)
        }
    }

    /// Without a pointer: Tab goes to the card, then to its artist, a link once the card has the keyboard.
    @Test(.enabled("this macOS doesn't hear the pretend keyboard") { await KeyboardNavigation.isHeard() })
    func tabReachesACardsArtist() async throws {
        try await TestWindow.with(Self.small, tabsEverywhere: true) { ytms in
            try await ytms.open("explore")
            let card = "2TON x FATLINDA - DOPAMINE, 2TONoffical"
            var reached: [String] = []
            for _ in 0..<60 where reached.last != card { try await reached.append(ytms.tab()) }
            try await reached.append(ytms.tab())
            #expect(!FakeYouTube.asked.contains { $0.hasPrefix("browse UC") })
            try await ytms.space()
            #expect(FakeYouTube.asked.contains { $0.hasPrefix("browse UC") } && ytms.player.current == nil,
                    "Tab went to \(reached), Space played \(ytms.player.current?.title ?? "nothing")")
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

    /// The names a line has no room for are still there for VoiceOver and the keyboard, and a click beside them isn't
    /// theirs.
    @Test func aNameCutOffIsStillReached() async throws {
        try await TestWindow.with(Self.small, player: .sidebar) { ytms in
            ytms.player.play([QueueItem(Self.song(by: ["Above & Beyond", "Richard Bedford", "Zoë Johnston"]))])
            try await ytms.settle()
            let names = try await ytms.elements.all.filter { $0.role == "Button" && $0.help == "Shows the artist" }
            #expect(names.map { $0.label } == ["Above & Beyond", "Richard Bedford", "Zoë Johnston"])
            try await ytms.press("Zoë Johnston")
            #expect(FakeYouTube.asked.contains("browse UCZoë Johnston"))
        }
    }

    /// All of what's cut short is in macOS's tooltip over it, also over a name that's a link; what fits has none.
    @Test(.enabled("this macOS keeps its tooltips to itself") { await TestWindow.tellsTooltips() })
    func theTooltipHasAllOfALineCutShort() async throws {
        try await TestWindow.with(Self.small, reduceMotion: true, player: .bar) { ytms in   // else the title moves instead
            let artists = ["Above & Beyond", "Richard Bedford", "Zoë Johnston"]
            var song = Self.song(by: artists, title: "Letters from the Long Way Home, Live at the Harbour")
            ytms.player.play([QueueItem(song)])
            try await ytms.settle()
            let line = artists.joined(separator: ", ") + " • Album"
            #expect(try await ytms.tooltip(over: song.title) == song.title)
            #expect(try await ytms.tooltip(over: "Above & Beyond") == line)

            song = Self.song(by: ["ABBA"], title: "SOS")
            ytms.player.play([QueueItem(song)])
            try await ytms.settle()
            #expect(try await ytms.tooltip(over: "SOS") == nil)
            #expect(try await ytms.tooltip(over: "ABBA") == nil)
        }
    }

    /// Cut short, the song's title moves along to its end once the pointer has rested on it, and comes back. A Hebrew one
    /// ends at its left. With Reduce Motion it stays where it is.
    @Test(.enabled("this macOS doesn't hear the pretend pointer") { await PretendPointer.isHeard() },
          arguments: ["bar", "sidebar", "now playing", "hebrew", "reduce motion"])
    func aTitleCutShortMovesToItsEnd(how: String) async throws {
        let staysStill = how == "reduce motion", title = how == "hebrew" ? "מכתבים מהדרך הארוכה הביתה, בהופעה חיה בנמל"
            : "Letters from the Long Way Home, Live at the Harbour" + (how == "now playing" ? " and in the Old Town Hall" : "")
        try await TestWindow.with(Self.small, reduceMotion: staysStill, player: how == "sidebar" ? .sidebar : .bar) { ytms in
            ytms.player.play([QueueItem(Self.song(by: ["ABBA"], title: title))])
            try await ytms.ask(["nowPlaying": how == "now playing"])
            @MainActor func shown() async throws -> Element {
                let titles = try await ytms.elements.all.filter { $0.value == title }
                return try #require(titles.last)
            }
            let rest = try await shown().frame
            try await ytms.point(at: shown())
            if staysStill {
                try await Task.sleep(for: .seconds(1))
                return #expect(try await shown().frame == rest)
            }
            try await ytms.settle { try await shown().frame != rest }
            let end = try await shown().frame
            #expect(end.width > rest.width + 10, "\(ytms.pointerNews)")
            #expect(abs(how == "hebrew" ? end.minX - rest.minX : end.maxX - rest.maxX) < 1, "\(rest) to \(end)")
            if how != "bar" { try await ytms.point(at: nil) }   // there, it comes back by itself
            try await ytms.settle { try await shown().frame == rest }
        }
    }

    /// The toolbar's is part of a button that says it, so it's looked at.
    @Test(.enabled("this macOS doesn't hear the pretend pointer") { await PretendPointer.isHeard() })
    func theToolbarsTitleMovesToo() async throws {
        try await TestWindow.with(Self.small) { ytms in
            let title = "Letters from the Long Way Home, Live at the Harbour and in the Old Town Hall"
            ytms.player.play([QueueItem(Self.song(by: ["ABBA"], title: title))])
            try await ytms.settle()
            let song = try await ytms.elements.control(title)
            let line = NSRect(x: song.frame.minX, y: song.frame.maxY - 15, width: song.frame.width, height: 15)
            let rest = try ytms.picture(of: line)
            try await ytms.point(on: line)
            try await ytms.settle { try ytms.picture(of: line) != rest }
            try await ytms.point(at: nil)
            try await ytms.settle { try ytms.picture(of: line) == rest }
        }
    }

    private static func song(by artists: [String], title: String = "Song") -> Track {
        Track(videoID: title, title: title, artists: artists.map { BrowseLink(name: $0, browseID: "UC" + $0) },
              album: BrowseLink(name: "Album", browseID: "MPREb_album"), duration: 200, thumbnails: [], isExplicit: false)
    }

    /// In the narrowest window, Up Next open, the choices on Search and Downloads held the bar wider than the window.
    @Test func theBarFitsTheNarrowestWindow() async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: 980, height: 700)) { ytms in
            try await ytms.ask(["upNext": true])
            for page in ["downloads", "search"] {
                if page == "search" { try await ytms.ask(["query": "queen"]) } else { try await ytms.open(page) }
                let account = try await ytms.elements.control("Account")
                #expect(ytms.window.frame.maxX - account.frame.maxX == 16, "\(page)")
            }
        }
    }

    /// There, the floating bar's controls left a song's title a letter or two.
    @Test(arguments: [980.0, 1060, 1600]) func theFloatingBarKeepsTheTitle(width: Double) async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: width, height: 700), player: .bar) { ytms in
            let title = "Letters from the Long Way Home, Live at the Harbour"
            ytms.player.play([QueueItem(Self.song(by: ["ABBA"], title: title))])
            try await ytms.settle()
            let elements = try await ytms.elements
            let shown = try #require(elements.all.last { $0.label == title || $0.value == title }).frame.width
            #expect(shown > 80, "\(shown) pt for the title")
            for name in ["Up Next", "Pause", "Play", "Previous", "Next", "Like"] {
                guard let control = elements.all.last(where: { $0.label == name && $0.frame.width > 0 }) else { continue }
                #expect(control.frame.maxX < ytms.window.frame.maxX - 12, "\(name) is off the bar")
            }
        }
    }

    /// There, an artist's Top songs were squeezed to a letter a line beside the latest video, and the head's buttons
    /// made the page wider than its room: its top and its end were out of reach.
    @Test func anArtistFitsTheNarrowestWindow() async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: 980, height: 700)) { ytms in
            try await ytms.ask(["upNext": true])
            try await ytms.open("UC1")
            let page = try #require(ytms.page), elements = try await ytms.pageElements
            let songs = try #require(elements.all.first { $0.label == "Top songs" })
            #expect(songs.frame.height < 30, "on one line")
            #expect(try elements.control("Radio").frame.maxX <= elements.control("See all").frame.maxX)
            let height = page.documentView?.frame.height
            try await ytms.resize(NSSize(width: 980, height: 3400))   // as tall as it really is, with room for all of it
            #expect(page.documentView?.frame.height == height)
        }
    }

    /// There, a playlist's buttons were cut to "Sh…" and "Ad…", and with Up Next open Play was too, and Sort went under it.
    /// A button has all of its name, or only its icon.
    @Test(arguments: [980.0, 1180], [false, true]) func aPlaylistsButtonsFit(width: Double, upNext: Bool) async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: 1600, height: 700)) { ytms in
            for (page, names) in [("VLPLmine", ["Play", "Shuffle", "Add Songs"]), ("MPREb_1", ["Play", "Shuffle"])] {
                try await ytms.resize(NSSize(width: 1600, height: 700))
                try await ytms.ask(["upNext": false])
                try await ytms.open(page)
                let wide = try await ytms.pageElements
                let whole = try names.map { try wide.control($0).frame.width }
                try await ytms.resize(NSSize(width: width, height: 700))
                try await ytms.ask(["upNext": upNext])
                let elements = try await ytms.pageElements
                for (name, whole) in zip(names, whole) {
                    let shown = try elements.control(name).frame.width
                    #expect(abs(shown - whole) < 1 || shown < 50 && name != "Play", "\(name) on \(page): \(shown) of \(whole)")
                }
                for control in elements.all where ["Button", "PopUpButton", "MenuButton", "TextField"].contains(control.role) {
                    #expect(control.frame.maxX <= elements.frame.maxX, "\(control.label) on \(page) is off the page")
                }
            }
        }
    }

    /// With Up Next open, Quick picks kept three songs across, however narrow: every name was "…".
    @Test(arguments: [980.0, 1180, 1600]) func quickPicksHaveRoomForNames(width: Double) async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: width, height: 700)) { ytms in
            try await ytms.open("home")
            for upNext in [false, true] {
                try await ytms.ask(["upNext": upNext])
                let songs = try await ytms.pageElements.all.filter { $0.role == "Button" && $0.frame.height == 52 }
                #expect(!songs.isEmpty)
                #expect(songs.allSatisfy { $0.frame.width >= 200 }, "\(songs.first?.frame.width ?? 0) wide")
            }
        }
    }

    /// There, Artist and Album took the room in a list of songs, and a title was down to "…". Album goes until there's
    /// room for it again. On the account's own playlist, with its handles, a short title is whole.
    @Test(arguments: [("liked", "Letters", 60.0), ("VLPLmine", "Song 1", 41)])
    func aSongsTitleKeepsItsRoom(page: String, title: String, least: Double) async throws {
        var library = Self.duets
        for n in library.liked.indices { library.liked[n].title = "Letters from the Long Way Home \(n)" }
        try await TestWindow.with(library, size: NSSize(width: 980, height: 700)) { ytms in
            @MainActor func hasAlbums() async throws -> Bool {
                try await ytms.pageElements.all.contains { $0.value == "Album" }
            }
            try await ytms.ask(["upNext": true])
            try await ytms.open(page)
            let room = try await ytms.pageElements.control(title).frame.width - 42   // without its cover
            #expect(room > least, "\(room) pt for the title")
            #expect(try await !hasAlbums())
            try await ytms.resize(NSSize(width: 1280, height: 700))
            #expect(try await hasAlbums() == (page == "liked"), "the playlist's songs have none")
        }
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

    /// A set's chapters: a tab in Now Playing, there only while what plays has some, and the one playing said with the
    /// position. A click goes to its start.
    @Test func chaptersOfWhatPlays() async throws {
        var library = Self.small
        library.descriptions["song1"] = "0:00 Opening\n0:20 Middle\n0:40 Closing"
        try await TestWindow.with(library) { ytms in
            try await ytms.press("Song 1", on: "songs")
            ytms.player.togglePlay()
            try await ytms.press("Open Now Playing")
            try await ytms.press("Chapters")
            #expect(try await ytms.elements.all.contains { $0.label == "Chapters · 3" })
            try await ytms.press("0:20, Middle")
            #expect(ytms.player.position == 20)
            let there = try await ytms.elements
            #expect(there.all.first { $0.label == "Playback position" }?.spoken == "0:20 of 3:01, Middle")

            try await ytms.press("Next")
            let after = try await ytms.elements
            #expect(ytms.player.current?.videoID == "song2")
            #expect(!after.all.contains { $0.label.hasPrefix("Chapter") })
            #expect(after.all.contains { $0.role == "Heading" && $0.label == "Up Next" }, "the panel goes back to Up Next")
        }
    }

    /// The pointer on Now Playing's seek bar shows where a click would land; off it, the bar is as it was.
    @Test func theSeekBarSaysWhereAClickLands() async throws {
        try await TestWindow.with(Self.small) { ytms in
            try await ytms.press("Song 1", on: "songs")
            ytms.player.togglePlay()
            try await ytms.press("Open Now Playing")
            let bar = try #require(await ytms.elements.all.first { $0.label == "Playback position" }).frame
            let around = bar.insetBy(dx: 0, dy: -30)   // the label is above the bar
            let rest = try ytms.picture(of: around)
            try await ytms.point(on: bar)
            try await ytms.settle { try ytms.picture(of: around) != rest }
            try await ytms.point(on: nil)
            try await ytms.settle { try ytms.picture(of: around) == rest }
        }
    }

    /// The setting puts Dislike before Like, which stays where it is; so does the title's end in the sidebar, where Save
    /// to Playlist makes room. A click goes on to the next song, and Undo gives the song its Like back.
    @Test(arguments: PlayerStyle.allCases) func dislikeGoesOnToTheNextSong(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, player: style) { ytms in
            try await ytms.press("Song 1", on: "songs")
            try await ytms.press("Like")
            let before = try await ytms.elements
            #expect(!before.all.contains { $0.label == "Dislike" }, "it starts off")
            let like = try before.control("Remove from Liked Songs").frame, save = try before.control("Save to Playlist").frame

            UserDefaults.standard.set(true, forKey: DislikeButton.key)
            let after = try await ytms.elements
            #expect(after.all.filter { $0.label == "Save to Playlist" }.count == 1)
            let dislike = try after.control("Dislike").frame
            if style != .bar { #expect(try after.control("Remove from Liked Songs").frame == like) }
            if style == .sidebar { #expect(dislike == save) }
            if style == .toolbar { #expect(abs(like.midX - dislike.midX - 28) < 1, "side by side: the title needs the room") }

            try await ytms.press("Dislike")
            #expect(ytms.player.current?.videoID == "song2")
            #expect(ytms.account.dislikedIDs == ["song1"] && !ytms.account.likedIDs.contains("song1"))
            #expect(FakeYouTube.asked.contains("like/dislike song1"))
            #expect(ytms.account.saver.change?.announcement == "Disliked Song 1")
            try await ytms.press("Undo")
            #expect(ytms.account.dislikedIDs.isEmpty && ytms.account.likedIDs.contains("song1"))
            #expect(FakeYouTube.asked.last { $0.hasPrefix("like/") } == "like/like song1")
            #expect(ytms.player.current?.videoID == "song2", "the music goes on")
        }
    }

    /// Back on a song that's disliked, the same button takes that back.
    @Test func dislikeIsTakenBackInNowPlaying() async throws {
        try await TestWindow.with(Self.small) { ytms in
            UserDefaults.standard.set(true, forKey: DislikeButton.key)
            try await ytms.press("Song 1", on: "songs")
            try await ytms.press("Open Now Playing")
            try await ytms.press("Dislike")
            _ = try await ytms.elements.control("Undo")
            try await ytms.press("Previous")
            #expect(ytms.player.current?.videoID == "song1")
            try await ytms.press("Remove Dislike")
            #expect(ytms.account.dislikedIDs.isEmpty && ytms.player.current?.videoID == "song1")
            #expect(FakeYouTube.asked.contains("like/removelike song1"))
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
