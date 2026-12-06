import SwiftUI
import YTMKit

@main
struct YTMSApp: App {
    @State private var player = Player(resolve: YTMSApp.stream)

    nonisolated private static func stream(_ videoID: String) async throws -> ResolvedStream {
        try await ytm.stream(videoID: videoID)
    }

    init() {
        // Artwork comes through AsyncImage → URLSession.shared; give it room to stay cached.
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .frame(minWidth: 900, minHeight: 600)
                .environment(player)
                .onAppear { SpaceToPlay.install(player) }
        }
        .commands { PlayerCommands(player: player) }
        Settings {
            SettingsView().environment(player)
        }
    }
}
