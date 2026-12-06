import SwiftUI

@main
struct YTMSApp: App {
    @State private var player = Player { _ in throw URLError(.unsupportedURL) }   // wired to YTMKit next

    var body: some Scene {
        WindowGroup {
            RootView()
                .frame(minWidth: 900, minHeight: 600)
                .environment(player)
        }
    }
}
