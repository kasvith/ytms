import SwiftUI
import YTMKit

extension EnvironmentValues {
    /// The picture of what's playing, in the windows that show one (Now Playing, the mini player).
    @Entry var videoPicture: VideoPicture?
}

extension FocusedValues {
    /// The same, for the Controls menu.
    @Entry var videoPicture: VideoPicture?
}

/// Video Quality, in the ⋯ menus and Controls while a video is watched: Auto, which says what it has got to, or one
/// of the sizes this video has. The choice is kept for every video.
struct VideoQualityMenu: View {
    let picture: VideoPicture
    @AppStorage(VideoPicture.qualityKey) private var quality = 0

    var body: some View {
        let picked = picture.size(picked: quality)?.lines ?? 0
        let auto = picked == 0 ? picture.lines.map { " (\($0)p)" } ?? "" : ""
        Picker("Video Quality", systemImage: "play.rectangle", selection: Binding { picked } set: { quality = $0 }) {
            Text("Auto\(auto)").tag(0)
            Divider()
            ForEach(picture.sizes.map(\.lines).filter { $0 >= 360 || $0 == picked }, id: \.self) { lines in
                Text(verbatim: "\(lines)p").badge(lines == 2160 ? Text("4K") : nil).tag(lines)
            }
        }
        .pickerStyle(.menu)
    }
}
