import SwiftUI

/// The menu bar item itself: the app's mark (with a dot for an update not yet seen), and, if
/// Settings › General says so, the song's title, cut short so it doesn't crowd the bar.
struct MenuBarLabel: View {
    let player: Player
    let updates: UpdateChecker
    @AppStorage("menuBarTitle") private var showsTitle = false

    var body: some View {
        Image(nsImage: updates.isUnseen ? AppMark.badged : AppMark.image)
        if showsTitle, let title = player.current?.title {
            Text(title.count > 24 ? title.prefix(23) + "…" : title)
        }
    }
}
