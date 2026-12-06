import SwiftUI
import YTMKit

@main
struct YTMSApp: App {
    @State private var player = Player(resolve: YTMSApp.stream)

    nonisolated private static func stream(_ videoID: String) async throws -> ResolvedStream {
        try await ytm.stream(videoID: videoID)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .frame(minWidth: 900, minHeight: 600)
                .environment(player)
        }
        Settings {
            SettingsView().environment(player)
        }
    }
}
