import SwiftUI
import YTMKit

/// The mini player's options, behind its ⋯ button and on right-click: its form, whether it stays
/// above other apps' windows and on every Space, and the way back to the main window.
struct MiniPlayerMenu: View {
    @AppStorage("miniPlayerForm") private var form = MiniPlayerForm.cover
    @AppStorage("miniPlayerKeepsOnTop") private var keepsOnTop = true
    @AppStorage("miniPlayerOnAllSpaces") private var onAllSpaces = true
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.chapters) private var chapters
    @Environment(\.videoPicture) private var picture

    var body: some View {
        if !chapters.isEmpty {
            ChaptersSubmenu()
            Divider()
        }
        if let picture, picture.hasSizes {
            VideoQualityMenu(picture: picture)
            Divider()
        }
        Picker("Form", selection: $form) {
            ForEach(MiniPlayerForm.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.inline)
        .labelsHidden()
        Divider()
        Toggle("Keep on Top", isOn: $keepsOnTop)
        Toggle("Show on All Spaces", isOn: $onAllSpaces)
        Divider()
        Button("Open ytms") { MainWindow.show(openWindow) }
        Button("Close Mini Player") { dismissWindow(id: MiniPlayer.id) }
    }
}
