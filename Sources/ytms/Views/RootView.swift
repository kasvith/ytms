import SwiftUI

enum SidebarItem: Hashable, Codable {
    case home, explore, liked, albums, artists, history, downloads, search
    /// An album (`MPREb_…`) or a playlist (`VL…`).
    case collection(String)
    /// An artist (`UC…`).
    case artist(String)
    /// A page Explore's buttons open: New releases, Charts, Moods & genres, one mood or genre.
    case browse(String, params: String?)
}

extension EnvironmentValues {
    /// The page the main window shows: cards and links set it to open theirs.
    @Entry var page: Binding<SidebarItem>?
}

/// The main window, laid out as in the design: the sidebar as a glass panel inset from the
/// window's edges, the bar of controls across the top of the content, the page under it, and
/// Up Next as a glass panel beside the page.
struct RootView: View {
    @State private var selection = SidebarItem.atLaunch
    /// Pages visited before and after this one, for Back and Forward.
    @State private var back: [SidebarItem] = []
    @State private var forward: [SidebarItem] = []
    @State private var traveling = false
    @State private var showsUpNext = false
    @State private var showsNowPlaying = false
    @State private var isFullScreen = false
    /// ⇧⌘S: the + of the player on screen opens Save to Playlist.
    @State private var savesToPlaylist = false
    /// The New Playlist sheet, from ⌘N, the sidebar's +, a song menu or Save Queue as Playlist….
    @State private var newPlaylist: NewPlaylistRequest?
    /// The Open Link sheet, from File › Open Link… (⌘U) or ⌘V with a link copied.
    @State private var openLink: OpenLinkRequest?
    /// Full screen's window buttons coming down with the menu bar.
    @State private var reveal = FullScreenReveal()
    @Environment(Account.self) private var account
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager
    @State private var query = ""
    @State private var submittedQuery = ""
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar
    @FocusState private var pageHasFocus: Bool
    @Namespace private var cover

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(selection: $selection, query: $query, search: search, cover: cover, showsUpNext: $showsUpNext)
                .frame(width: 244)
                .padding(8)
                .followsMenuBar(reveal)   // full screen: the window buttons land in its top row
                .zIndex(1)   // over the page while the cover flies back into its player card
            VStack(spacing: 10) {
                TopBar(canGoBack: !back.isEmpty, canGoForward: !forward.isEmpty,
                       goBack: { travel(from: &back, to: &forward) },
                       goForward: { travel(from: &forward, to: &back) },
                       showsUpNext: $showsUpNext, cover: cover)
                    .padding(.top, 12)
                    // Full screen: below the menu bar, on a sheet of blur over the page.
                    .background(alignment: .bottom) {
                        MenuBarBackdrop(reveal: reveal, barHeight: 56).padding(.horizontal, -16)
                    }
                    .followsMenuBar(reveal)
                    .zIndex(1)   // over the page while the cover flies back into it
                HStack(alignment: .top, spacing: 16) {
                    page
                        .id(selection)
                        .transition(.rise(reduceMotion: reduceMotion))
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // Up Next coming or going: the page takes its new width at once and only the
                        // panel moves. Animated, a grid reflowed mid-way and its cards wobbled.
                        .transaction(value: showsUpNext) { $0.animation = nil }
                        // The window's first focus, and again on each new page (its old one going
                        // took focus with it): not the search field (Space would type into it) nor,
                        // with keyboard navigation on, Shuffle. defaultFocus alone loses.
                        .focusable()
                        .focusEffectDisabled()
                        .focused($pageHasFocus)
                        .task(id: selection) { pageHasFocus = true }
                        .linkDrop(.play, cornerRadius: 16)
                    if showsUpNext {
                        // Built only while it shows: hidden, it still rebuilt on every queue change.
                        UpNextView { showsUpNext = false }
                            .linkDrop(.addToQueue, cornerRadius: 24)
                            .frame(width: 304)
                            .padding(.bottom, 16)
                            .transition(.slide(reduceMotion: reduceMotion))
                    }
                }
                .animation(.spring(duration: 0.4, bounce: 0.2), value: selection)
                .overlay(alignment: .bottom) {   // above the floating bar, centred under the page
                    if !showsNowPlaying { PlaylistChangeBanner().padding(.bottom, 22) }
                }
                // As in the design, the floating bar runs the whole width, under Up Next too.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if style == .bar { PlayerBar(showsUpNext: $showsUpNext, cover: cover) }
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
        }
        .animation(.snappy(duration: 0.3), value: showsUpNext)
        .background { WindowWash() }
        .ignoresSafeArea()
        .toolbar {
            // A toolbar so the window's close, minimise and zoom buttons sit 26 pt in, inside the
            // sidebar panel, rather than 16 pt in, across its rounded corner. Its one item, just after
            // them, takes clicks there: Now Playing's close button, an empty spot otherwise. In full
            // screen the toolbar only comes down with the menu bar, bringing this Close beside the
            // window's buttons; Now Playing shows its own until then, and that one takes Esc.
            ToolbarItem {
                ZStack {
                    FullScreenToolbarHook(reveal: reveal)
                        .frame(width: 1, height: 1)
                        .accessibilityHidden(true)
                    if showsNowPlaying {
                        Button("Close Now Playing", systemImage: "chevron.down") { showsNowPlaying = false }
                            .keyboardShortcut(isFullScreen ? nil : .cancelAction)
                    }
                }
            }
            .sharedBackgroundVisibility(showsNowPlaying ? .visible : .hidden)
        }
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        // Full screen: no band (FullScreenToolbarHook). The window buttons come down with the menu
        // bar; the sidebar and the bar of controls move down for them, the page stays still.
        .windowToolbarFullScreenVisibility(.onHover)
        .background { FullScreenReader(isFullScreen: $isFullScreen) }
        .onChange(of: showsNowPlaying) { _, shows in
            if !shows { pageHasFocus = true }   // back to the page, not the toolbar's first button
        }
        .onChange(of: selection) { old, _ in
            if traveling {
                traveling = false
            } else {
                back.append(old)
                forward.removeAll()
            }
        }
        .onChange(of: selection) { _, page in page.remember() }
        .overlay {
            if showsNowPlaying {
                // A quick fade, while the cover flies between the bar and its place here.
                NowPlayingView(cover: cover)
                    .ignoresSafeArea()
                    .transition(.opacity.animation(.easeOut(duration: 0.2)))
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.15), value: showsNowPlaying)
        .overlay(alignment: .bottom) {
            if showsNowPlaying { PlaylistChangeBanner().padding(.bottom, 22) }
        }
        .environment(\.showsNowPlaying, $showsNowPlaying)
        .environment(\.isFullScreen, isFullScreen)
        .environment(reveal)
        .environment(\.page, $selection)
        .environment(\.saveToPlaylistRequest, $savesToPlaylist)
        .environment(\.newPlaylist, $newPlaylist)
        .environment(\.openLink, $openLink)
        .sheet(item: $newPlaylist, content: NewPlaylistSheet.init)
        .sheet(item: $openLink, content: OpenLinkSheet.init)
        .background { PasteLinkMonitor { openLink = OpenLinkRequest(text: $0) } }
        .focusedSceneValue(\.nowPlaying, $showsNowPlaying)
        .focusedSceneValue(\.saveToPlaylist, $savesToPlaylist)
        .focusedSceneValue(\.newPlaylist, $newPlaylist)
        .focusedSceneValue(\.openLink, $openLink)
        // Save to Playlist's changes go on this window's undo list, wherever they were made.
        .onChange(of: undoManager, initial: true) { account.saver.undoManager = undoManager }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .devUI)) { note in
            let ask = note.userInfo ?? [:]
            switch ask["page"] as? String {
            case "home": selection = .home
            case "explore": selection = .explore
            case "liked": selection = .liked
            case "search": selection = .search
            case "history": selection = .history
            case "downloads": selection = .downloads
            case "albums": selection = .albums
            case "artists": selection = .artists
            case let id? where id.hasPrefix("VL") || id.hasPrefix("MPRE"): selection = .collection(id)
            case let id? where id.hasPrefix("UC"): selection = .artist(id)
            default: break
            }
            if let open = ask["upNext"] as? Bool { showsUpNext = open }
            if let open = ask["nowPlaying"] as? Bool { showsNowPlaying = open }
            if let tab = ask["tab"] as? String { UserDefaults.standard.set(tab, forKey: "nowPlayingTab") }
            if let typed = ask["query"] as? String {   // typed in the search field, then Return
                query = typed
                search()
            }
        }
        .onChange(of: selection, initial: true) { DevTrace.note("page: \(selection)") }
        .onChange(of: submittedQuery) { DevTrace.note("search: \(submittedQuery)") }
        .onChange(of: showsNowPlaying) { DevTrace.note("Now Playing \(showsNowPlaying ? "opened" : "closed")") }
        .onChange(of: showsUpNext) { DevTrace.note("Up Next \(showsUpNext ? "opened" : "closed")") }
        #endif
    }

    @ViewBuilder private var page: some View {
        switch selection {
        case .home:
            // Signing in or out reloads Home, as does Restricted Mode.
            HomeView().id([account.isSignedIn, account.restrictedMode])
        case .liked:
            LikedSongsView()
        case .albums:
            LibraryView(section: .albums, title: "Albums").id(account.isSignedIn)
        case .artists:
            LibraryView(section: .artists, title: "Artists").id(account.isSignedIn)
        case .history:
            HistoryView()
        case .downloads:
            DownloadsView()
        case .search:
            SearchView(query: submittedQuery)
        case .collection(let id):
            CollectionView(browseID: id)
        case .artist(let id):
            ArtistView(browseID: id)
        case .explore:
            BrowseView(browseID: "FEmusic_explore", title: "Explore")
        case .browse(let id, let params):
            BrowseView(browseID: id, params: params)
        }
    }

    private func search() {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        submittedQuery = query
        selection = .search
    }

    /// Back or Forward: the page we leave goes on the other list.
    private func travel(from: inout [SidebarItem], to: inout [SidebarItem]) {
        guard let page = from.popLast() else { return }
        to.append(selection)
        traveling = true
        selection = page
    }
}

/// The window's ground: the playing song's cover, blurred into a wash of its colours across the
/// top, fading into the ground below. The sidebar's and the bar's glass pick it up. It reads the
/// song itself, so a new song redraws just this, not the window around it.
private struct WindowWash: View {
    @Environment(Player.self) private var player

    var body: some View {
        Color.canvas
            .overlay(alignment: .top) {
                Color.clear
                    .frame(height: 470)
                    .overlay(alignment: .top) {
                        ArtworkView(url: player.current?.artworkURL)
                            .frame(height: 620)
                            .padding(.horizontal, -120)   // wider than the window, so the blur has no edge
                            .offset(y: -220)
                            .blur(radius: 80)
                            .saturation(1.3)
                            .opacity(0.45)
                            .id(player.current?.artworkURL)
                            .transition(.opacity)
                    }
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                                 .init(color: .clear, location: 0.92)],
                                         startPoint: .top, endPoint: .bottom))
                    .animation(.easeInOut(duration: 0.8), value: player.current?.artworkURL)
            }
            .accessibilityHidden(true)
    }
}
