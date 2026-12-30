import SwiftUI
import YTMKit

extension EnvironmentValues {
    /// The chapters of what's playing, in the windows that look for them (Now Playing, the mini player).
    @Entry var chapters: [Chapter] = []
}

extension [Chapter] {
    func playing(at seconds: Double) -> Chapter? { last { $0.start <= seconds } }
}

/// The name of the chapter playing, between Now Playing's two times. A click lists them all.
struct ChapterMenu: View {
    let current: Chapter

    var body: some View {
        Menu {
            ChapterItems(current: current)
        } label: {
            HStack(spacing: 4) {
                Text(current.title).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .semibold))
            }
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(GlyphButtonStyle(size: 22))
        .help("Chapters")
        .accessibilityLabel("Chapter")
        .accessibilityValue(current.title)
    }
}

/// The same list in the mini player's ⋯ menu, while what plays has chapters.
struct ChaptersSubmenu: View {
    @Environment(Player.self) private var player
    @Environment(\.chapters) private var chapters

    var body: some View {
        Menu("Chapters") { ChapterItems(current: chapters.playing(at: player.position)) }
    }
}

/// The chapters as a menu's items, the one playing ticked. A click goes to its start. It's handed the one playing, so
/// the clock going on doesn't make them all again.
private struct ChapterItems: View {
    let current: Chapter?
    @Environment(Player.self) private var player
    @Environment(\.chapters) private var chapters

    var body: some View {
        ForEach(chapters, id: \.start) { chapter in
            Toggle(isOn: Binding(get: { chapter == current }, set: { _ in player.seek(to: chapter.start) })) {
                Text(chapter.title)
            }
            .badge(Text(timeText(chapter.start)))
        }
    }
}
