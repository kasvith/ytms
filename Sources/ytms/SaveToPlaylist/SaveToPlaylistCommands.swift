import SwiftUI

extension FocusedValues {
    /// The window's ⇧⌘S: its `saveToPlaylistRequest`.
    @Entry var saveToPlaylist: Binding<Bool>?
}

/// File ▸ Save to Playlist… (⇧⌘S): Save to Playlist for the playing song, from the + of the player on screen.
struct SaveToPlaylistCommands: Commands {
    let player: Player
    let account: Account
    @FocusedValue(\.saveToPlaylist) private var request

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Save to Playlist…") { request?.wrappedValue = true }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(request == nil || player.current == nil || !account.isSignedIn)
        }
    }
}
