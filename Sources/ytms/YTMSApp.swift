import SwiftUI
import YTMKit

@main
struct YTMSApp: App {
    @State private var player = Player(resolve: YTMSApp.stream, radio: YTMSApp.radio)
    @State private var account = Account()
    @AppStorage("menuBarExtra") private var showsMenuBarExtra = true
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("accent") private var accent = AccentChoice.red

    nonisolated private static func stream(_ videoID: String) async throws -> ResolvedStream {
        try await ytm.stream(videoID: videoID)
    }

    nonisolated private static func radio(_ videoID: String) async throws -> [QueueItem] {
        try await ytm.radio(videoID: videoID).map(QueueItem.init)
    }

    init() {
        // Artwork comes through AsyncImage → URLSession.shared; give it room to stay cached.
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .frame(minWidth: 980, minHeight: 600)
                .environment(player)
                .environment(account)
                .tint(accent.color)
                // NSApp's appearance reaches every window (Settings, the mini player, the menu bar
                // item); preferredColorScheme would only reach this one.
                .onChange(of: appearance, initial: true) { NSApp.appearance = appearance.nsAppearance }
                .onAppear {
                    SpaceToPlay.install(player)
                    #if DEBUG
                    DevHarness.start(player: player, account: account)
                    #endif
                }
                .task { await account.restore() }
        }
        .commands { PlayerCommands(player: player) }
        Window("Mini Player", id: "mini") {
            MiniPlayerView().environment(player).tint(accent.color)
        }
        .windowLevel(.floating)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowBackgroundDragBehavior(.enabled)
        .defaultPosition(.topTrailing)
        .keyboardShortcut("m", modifiers: [.command, .option])
        Settings {
            SettingsView().environment(player).tint(accent.color)
        }
        MenuBarExtra("ytms", systemImage: "music.note", isInserted: $showsMenuBarExtra) {
            MenuBarPlayer().environment(player).tint(accent.color)
        }
        .menuBarExtraStyle(.window)
    }
}
