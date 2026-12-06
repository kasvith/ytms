import SwiftUI

enum SidebarItem: Hashable {
    case home, explore, liked, albums, artists, history, downloads, search
}

/// The main window: sidebar, content, the player in the toolbar, Up Next as an inspector.
struct RootView: View {
    @State private var selection: SidebarItem? = .home
    /// Pages visited before and after this one, for Back and Forward.
    @State private var back: [SidebarItem] = []
    @State private var forward: [SidebarItem] = []
    @State private var traveling = false
    @State private var showsUpNext = false
    @State private var showsNowPlaying = false
    @Environment(Account.self) private var account
    @State private var query = ""
    @State private var submittedQuery = ""
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar

    var body: some View {
        NavigationSplitView {
            Sidebar(selection: $selection)
                .navigationSplitViewColumnWidth(min: 220, ideal: 244)
                .toolbar(removing: .sidebarToggle)
                .safeAreaInset(edge: .bottom) {
                    if style == .sidebar { SidebarPlayerCard() }
                }
        } detail: {
            NavigationStack {
                Group {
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Inside the stack, which paints its own ground over anything behind it. Mirrored
                // under the sidebar's glass, so the wash runs the window's width.
                .background { WindowWash().backgroundExtensionEffect() }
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
        .onChange(of: selection) { old, _ in
            if traveling {
                traveling = false
            } else if let old {
                back.append(old)
                forward.removeAll()
            }
        }
        .inspector(isPresented: $showsUpNext) {
            // Built only while it shows: closed, it still rebuilt on every queue change.
            if showsUpNext { UpNextView { showsUpNext = false } }
        }
        .inspectorColumnWidth(min: 280, ideal: 304)
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Back", systemImage: "chevron.left") { travel(from: &back, to: &forward) }
                    .disabled(back.isEmpty)
                    .keyboardShortcut("[")
                Button("Forward", systemImage: "chevron.right") { travel(from: &forward, to: &back) }
                    .disabled(forward.isEmpty)
                    .keyboardShortcut("]")
            }
            if style == .toolbar {
                ToolbarItemGroup(placement: .principal) { TransportButtons() }
                // Its own surface, as in Music: in the buttons' capsule both were crowded.
                ToolbarItem(placement: .principal) { NowPlayingLCD() }
                    .sharedBackgroundVisibility(.hidden)
                ToolbarItemGroup(placement: .principal) { PlayerExtras(showsUpNext: $showsUpNext) }
            } else {
                ToolbarItem(placement: .primaryAction) {
                    Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
                        .keyboardShortcut("u", modifiers: [.command, .option])
                }
            }
            ToolbarItem(placement: .primaryAction) {
                SettingsLink { Label("Settings", systemImage: "gearshape") }
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) { AccountButton() }
                .sharedBackgroundVisibility(account.isSignedIn ? .hidden : .automatic)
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
    }

    /// Back or Forward: the page we leave goes on the other list.
    private func travel(from: inout [SidebarItem], to: inout [SidebarItem]) {
        guard let page = from.popLast() else { return }
        if let selection { to.append(selection) }
        traveling = true
        selection = page
    }
}

/// Home and Explore, then the library (or, signed out, an offer to sign in).
private struct Sidebar: View {
    @Binding var selection: SidebarItem?
    @Environment(Account.self) private var account
    @State private var signingIn = false

    var body: some View {
        List(selection: $selection) {
            Label("Home", systemImage: "house").tag(SidebarItem.home)
            Label("Explore", systemImage: "safari").tag(SidebarItem.explore)
            if account.isSignedIn {
                Section("Library") {
                    Label("Liked Songs", systemImage: "hand.thumbsup").tag(SidebarItem.liked)
                    Label("Albums", systemImage: "opticaldisc").tag(SidebarItem.albums)
                    Label("Artists", systemImage: "person").tag(SidebarItem.artists)
                    Label("History", systemImage: "clock").tag(SidebarItem.history)
                    Label("Downloads", systemImage: "arrow.down.to.line").tag(SidebarItem.downloads)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your library").fontWeight(.semibold)
                    Text("Sign in to see your playlists, likes and history.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Sign In…") { signingIn = true }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.fill.tertiary, in: .rect(cornerRadius: 14))
                .padding(.top, 14)
                .selectionDisabled()
                .listRowSeparator(.hidden)
            }
        }
        .sheet(isPresented: $signingIn) {
            SignInView { cookies in Task { await account.signIn(cookies: cookies) } }
        }
    }
}

/// The window's ground: the playing song's cover, blurred into a wash of its colours across the
/// top, fading into the ground below. The sidebar's and toolbar's glass pick it up. It reads the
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
                    .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear],
                                         startPoint: .top, endPoint: .bottom))
                    .animation(.easeInOut(duration: 0.8), value: player.current?.artworkURL)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}
