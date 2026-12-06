import SwiftUI
import YTMKit

@main
struct YTMSApp: App {
    @State private var player = Player(resolve: YTMSApp.stream)
    @State private var account = Account()
    @AppStorage("menuBarExtra") private var showsMenuBarExtra = true

    nonisolated private static func stream(_ videoID: String) async throws -> ResolvedStream {
        try await ytm.stream(videoID: videoID)
    }

    init() {
        // Artwork comes through AsyncImage → URLSession.shared; give it room to stay cached.
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .frame(minWidth: 900, minHeight: 600)
                .environment(player)
                .environment(account)
                .onAppear {
                    SpaceToPlay.install(player)
                    #if DEBUG
                    DevHarness.start(player: player, account: account)
                    #endif
                }
        }
        .commands { PlayerCommands(player: player) }
        Window("Mini Player", id: "mini") {
            MiniPlayerView().environment(player)
        }
        .windowLevel(.floating)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowBackgroundDragBehavior(.enabled)
        .defaultPosition(.topTrailing)
        .keyboardShortcut("m", modifiers: [.command, .option])
        Settings {
            SettingsView().environment(player)
        }
        MenuBarExtra("ytms", systemImage: "music.note", isInserted: $showsMenuBarExtra) {
            MenuBarPlayer().environment(player)
        }
        .menuBarExtraStyle(.window)
    }
}
