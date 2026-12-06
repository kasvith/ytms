import SwiftUI

enum SidebarItem: Hashable {
    case home, explore, liked, albums, history, downloads
}

/// The main window: sidebar, content, the player in the toolbar, Up Next as an inspector.
struct RootView: View {
    @State private var selection: SidebarItem? = .home
    @State private var showsUpNext = false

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
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            NavigationStack {
                ContentUnavailableView("Coming soon", systemImage: "music.note",
                                       description: Text("This page isn't built yet."))
            }
        }
        .inspector(isPresented: $showsUpNext) {
            UpNextView().inspectorColumnWidth(min: 260, ideal: 300)
        }
        .toolbar {
            ToolbarItemGroup(placement: .principal) { TransportButtons() }
            ToolbarItem(placement: .principal) { NowPlayingLCD() }
            ToolbarItem(placement: .primaryAction) {
                Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
                    .keyboardShortcut("u", modifiers: [.command, .option])
            }
        }
    }
}
