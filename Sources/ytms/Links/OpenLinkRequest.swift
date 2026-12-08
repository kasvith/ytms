import SwiftUI

extension EnvironmentValues {
    /// The main window's Open Link sheet: setting it opens the sheet.
    @Entry var openLink: Binding<OpenLinkRequest?>?
}

extension FocusedValues {
    /// The main window's Open Link sheet, for File › Open Link….
    @Entry var openLink: Binding<OpenLinkRequest?>?
}

/// File › Open Link… (⌘U), ⌘V in the window with a link copied, or a dropped link that won't play: the Open
/// Link sheet, with `text` in it.
struct OpenLinkRequest: Identifiable {
    let id = UUID()
    var text = ""
}
