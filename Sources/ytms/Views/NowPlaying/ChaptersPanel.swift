import SwiftUI
import YTMKit

/// Now Playing's Chapters tab: what plays, part by part. A click goes to a part's start.
struct ChaptersPanel: View {
    @Environment(Player.self) private var player
    @Environment(\.chapters) private var chapters

    var body: some View {
        let current = chapters.playing(at: player.position)
        VStack(alignment: .leading, spacing: 0) {
            Text("Chapters · \(chapters.count)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
                .padding(EdgeInsets(top: 16, leading: 20, bottom: 6, trailing: 20))
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(chapters, id: \.start) { chapter in
                            ChapterRow(chapter: chapter, isCurrent: chapter == current)
                        }
                    }
                    .padding(EdgeInsets(top: 0, leading: 14, bottom: 14, trailing: 14))
                }
                .onAppear { scroller.scrollTo(current?.start, anchor: .center) }
            }
        }
    }
}

private struct ChapterRow: View {
    let chapter: Chapter
    let isCurrent: Bool
    @Environment(Player.self) private var player
    @State private var isPointed = false

    var body: some View {
        Button { player.seek(to: chapter.start) } label: {
            HStack(spacing: 10) {
                Text(timeText(chapter.start))
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 46, alignment: .leading)
                Text(chapter.title)
                    .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .helpWhereCut(chapter.title, isOn: isPointed)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
            .background(.white.opacity(isCurrent ? 0.1 : isPointed ? 0.08 : 0), in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isPointed = $0 }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
