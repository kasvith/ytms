import SwiftUI

/// The menu bar item's panel, as in the design: the song with its like, the controls, the next
/// three songs, then Crossfade, the sleep timer and Open ytms, and a new version when there is one.
/// Opening it shows that version, so the dot on the menu bar icon goes.
struct MenuBarPlayer: View {
    @Environment(Player.self) private var player
    @Environment(UpdateChecker.self) private var updates
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let upcoming = Array(player.queue.dropFirst((player.index ?? -1) + 1).prefix(3))
        VStack(alignment: .leading, spacing: 10) {
            MenuBarSong()
            SeekBar(thickness: 4)
                .disabled(player.current == nil)
            MenuBarTransport()
            if !upcoming.isEmpty {
                Divider()
                MenuBarUpNext(items: upcoming)
            }
            Divider()
            VStack(spacing: 0) {
                CrossfadeMenu()
                SleepTimerMenu()
                Button(action: openMain) {
                    MenuRowLabel(title: "Open ytms") { Text("⌘0") }
                }
                .keyboardShortcut("0")
                if let release = updates.available {
                    let installing = updates.installState == .installing
                    Button(action: openUpdate) {
                        MenuRowLabel(title: installing ? "Installing v\(release.version)…"
                                                       : "Update to v\(release.version)…") {}
                    }
                    .disabled(installing)
                }
            }
            .buttonStyle(MenuRowStyle())
        }
        .padding(12)
        .frame(width: 320)
        .background(MenuBarPanelPlacement())
        .onAppear(perform: updates.markSeen)
    }

    private func openMain() { MainWindow.show(openWindow) }

    private func openUpdate() { UpdateWindow.show(openWindow) }
}
