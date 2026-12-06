import SwiftUI

enum SidebarItem: Hashable {
    case home, explore, liked, albums, history, downloads, search
}

/// The main window: sidebar, content, the player in the toolbar, Up Next as an inspector.
struct RootView: View {
    @State private var selection: SidebarItem? = .home
    @State private var showsUpNext = false
    @State private var showsNowPlaying = false
    @Environment(Account.self) private var account
    @State private var query = ""
    @State private var submittedQuery = ""
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("accent") private var accent = AccentChoice.system

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Label("Home", systemImage: "house").tag(SidebarItem.home)
                Label("Explore", systemImage: "safari").tag(SidebarItem.explore)
                Section("Library") {
                    Label("Liked Songs", systemImage: "hand.thumbsup").tag(SidebarItem.liked)
                    Label("Albums", systemImage: "square.stack").tag(SidebarItem.albums)
                    Label("History", systemImage: "clock").tag(SidebarItem.history)
                    Label("Downloads", systemImage: "arrow.down.circle").tag(SidebarItem.downloads)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
            .safeAreaInset(edge: .bottom) {
                if style == .sidebar { SidebarPlayerCard() }
            }
        } detail: {
            NavigationStack {
                switch selection {
                case .home, nil:
                    HomeView().id(account.isSignedIn)   // signing in or out reloads Home
                case .liked:
                    LikedSongsView()
                case .search:
                    SearchView(query: submittedQuery)
                default:
                    ContentUnavailableView("Coming soon", systemImage: "music.note",
                                           description: Text("This page isn't built yet."))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if style == .bar { PlayerBar(showsUpNext: $showsUpNext) }
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Songs, albums, artists")
        .onSubmit(of: .search) {
            submittedQuery = query
            selection = .search
        }
        .inspector(isPresented: $showsUpNext) {
            UpNextView().inspectorColumnWidth(min: 260, ideal: 300)
        }
        .toolbar {
            if style == .toolbar {
                ToolbarItemGroup(placement: .principal) { TransportButtons() }
                ToolbarItem(placement: .principal) { NowPlayingLCD() }
            }
            ToolbarItem(placement: .primaryAction) { AccountButton() }
            ToolbarItem(placement: .primaryAction) {
                Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
                    .keyboardShortcut("u", modifiers: [.command, .option])
            }
        }
        .overlay {
            if showsNowPlaying {
                NowPlayingView().transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.35), value: showsNowPlaying)
        .toolbarVisibility(showsNowPlaying ? .hidden : .automatic, for: .windowToolbar)
        .environment(\.showsNowPlaying, $showsNowPlaying)
        .focusedSceneValue(\.nowPlaying, $showsNowPlaying)
        .tint(accent.color)
        .preferredColorScheme(appearance.colorScheme)
    }
}
