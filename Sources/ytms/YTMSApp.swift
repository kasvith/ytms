import SwiftUI
import YTMKit

@main
struct YTMSApp: App {
    @State private var player: Player
    @State private var account = Account()
    @State private var downloads: Downloads
    @State private var sleepTimer: SleepTimer
    @State private var discordPresence: DiscordPresence
    @State private var updates: UpdateChecker
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    @AppStorage("menuBarExtra") private var showsMenuBarExtra = true
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("accent") private var accent = AccentChoice.red

    /// A downloaded song plays from its file, offline, and isn't reported to History.
    nonisolated private static func stream(_ videoID: String, downloads: Downloads) async throws -> ResolvedStream {
        if let local = await downloads.localStream(videoID) { return local }
        return try await ytm.stream(videoID: videoID)
    }

    /// Plays reach the account's History unless Settings › General says not to.
    nonisolated private static func report(_ tracking: PlaybackTracking, played: TimeInterval) async {
        guard UserDefaults.standard.object(forKey: "reportHistory") as? Bool ?? true else { return }
        do {
            try await ytm.reportPlayback(tracking, played: played)
            await devLog("history: reported \(Int(played))s played")
        } catch {
            await devLog("history report failed: \(error.localizedDescription)")
        }
    }

    nonisolated private static func radio(_ videoID: String) async throws -> [QueueItem] {
        try await ytm.radio(videoID: videoID).map(QueueItem.init)
    }

    init() {
        // Artwork comes through AsyncImage → URLSession.shared; give it room to stay cached.
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
        let downloads = Downloads()
        _downloads = State(initialValue: downloads)
        let player = Player(resolve: { try await YTMSApp.stream($0, downloads: downloads) },
                            radio: YTMSApp.radio, report: YTMSApp.report)
        _player = State(initialValue: player)
        _sleepTimer = State(initialValue: SleepTimer(player: player))
        SongNotifications.watch(player)
        let discordPresence = DiscordPresence(player: player)
        discordPresence.start()
        _discordPresence = State(initialValue: discordPresence)
        let updates = UpdateChecker()
        updates.start()
        _updates = State(initialValue: updates)
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .frame(minWidth: 980, minHeight: 600)
                .environment(player)
                .environment(account)
                .environment(downloads)
                .tint(accent.tint)
                // NSApp's appearance reaches every window (Settings, the mini player, the menu bar
                // item); preferredColorScheme would only reach this one.
                .onChange(of: appearance, initial: true) { NSApp.appearance = appearance.nsAppearance }
                .onAppear {
                    SpaceToPlay.install(player)
                    appDelegate.player = player
                    appDelegate.account = account
                    appDelegate.updates = updates
                    appDelegate.openWindow = openWindow
                    #if DEBUG
                    DevHarness.start(player: player, account: account)
                    #endif
                }
                .task {
                    await downloads.load()   // first: offline, it's all there is to play
                    await account.restore()
                    await downloads.refreshPlaylists()
                }
                .alert("Couldn't Download", isPresented: $downloads.showsProblem, presenting: downloads.problem) { _ in
                    Button("OK", role: .cancel) {}
                } message: { Text($0) }
        }
        .commands {
            PlayerCommands(player: player)
            UpdateCommands(updates: updates)
        }
        Window("Mini Player", id: "mini") {
            MiniPlayerView().environment(player).environment(account).tint(accent.tint)
        }
        .windowLevel(.floating)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowBackgroundDragBehavior(.enabled)
        .defaultPosition(.topTrailing)
        .keyboardShortcut("m", modifiers: [.command, .option])
        // Floating, like Tic's: it's waiting on an answer. Never restored or in the Window menu: it only
        // means something while there's an update or a check to show.
        Window("Software Update", id: UpdateWindow.id) {
            UpdateView().environment(updates).tint(accent.tint)
        }
        .windowLevel(.floating)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)
        .commandsRemoved()
        Settings {
            SettingsView().environment(player).environment(account).environment(updates).tint(accent.tint)
        }
        MenuBarExtra(isInserted: $showsMenuBarExtra) {
            MenuBarPlayer()
                .environment(player)
                .environment(account)
                .environment(sleepTimer)
                .environment(updates)
                .tint(accent.tint)
        } label: {
            MenuBarLabel(player: player, updates: updates)
        }
        .menuBarExtraStyle(.window)
    }
}
