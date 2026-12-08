import SwiftUI
import YTMKit

/// The songs after the playing one. Offsets here start after it; the queue's start at its top. A row drags to a new
/// place among them, or out onto a sidebar playlist. (A List's rows wouldn't lift off with a drag of their own.)
struct UpcomingList: View {
    /// A QueueRow's: its 34 pt cover and padding. One height, so the pointer's height says which gap it's over.
    private static let rowHeight: CGFloat = 46
    @Environment(Player.self) private var player
    /// The gap a dragged row is over.
    @State private var gap: Int?

    var body: some View {
        let base = (player.index ?? -1) + 1
        // ponytail: the next 200, so a whole library played as one queue stays quick to show and
        // reorder; more if anyone wants to reorder further down.
        let upcoming = Array(player.queue.enumerated().dropFirst(base).prefix(200))
        let more = player.queue.count - base - upcoming.count
        if !upcoming.isEmpty {
            Text("Next")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(EdgeInsets(top: 12, leading: 6, bottom: 4, trailing: 6))
                .accessibilityAddTraits(.isHeader)
        }
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(upcoming, id: \.element.id) { i, item in
                    Button { player.start(i) } label: {
                        QueueRow(item: item, showsHandle: true).frame(height: Self.rowHeight)
                    }
                    .buttonStyle(.plain)
                    .songDrag(queued: item.id) { [Track(item)] }
                    .contextMenu {
                        Button("Remove from Queue", role: .destructive) { player.remove(atOffsets: [i]) }
                    }
                }
            }
            .contentShape(.rect)
            .onDrop(of: [SongDrag.type],
                    delegate: QueueRowDrop(rowHeight: Self.rowHeight, rows: upcoming.count, gap: $gap) { id, gap in
                        guard let from = player.queue.firstIndex(where: { $0.id == id }) else { return }
                        player.move(fromOffsets: [from], toOffset: base + gap)
                    })
            .overlay(alignment: .topLeading) {
                if let gap {
                    Capsule()
                        .fill(.tint)
                        .frame(height: 3)
                        .offset(y: CGFloat(gap) * Self.rowHeight - 1.5)
                        .allowsHitTesting(false)
                }
            }
            if more > 0 {
                Text("and \(more) more")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
