import SwiftUI

/// The songs after the playing one. Offsets here start after it; the queue's start at its top.
struct UpcomingList: View {
    @Environment(Player.self) private var player

    var body: some View {
        let base = (player.index ?? -1) + 1
        // ponytail: the next 200, so a whole library played as one queue stays quick to show and
        // reorder; a lazy list with drag and drop if anyone wants to reorder further down.
        let upcoming = Array(player.queue.enumerated().dropFirst(base).prefix(200))
        let more = player.queue.count - base - upcoming.count
        if !upcoming.isEmpty {
            Text("Next")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(EdgeInsets(top: 12, leading: 6, bottom: 4, trailing: 6))
                .accessibilityAddTraits(.isHeader)
        }
        List {
            ForEach(upcoming, id: \.element.id) { i, item in
                Button { player.start(i) } label: {
                    QueueRow(item: item, showsHandle: true)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Remove from Queue", role: .destructive) { player.remove(atOffsets: [i]) }
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .onMove { source, destination in
                player.move(fromOffsets: IndexSet(source.map { $0 + base }), toOffset: destination + base)
            }
            if more > 0 {
                Text("and \(more) more")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // The list's own row inset, which listRowInsets leaves: rows line up with the playing one.
        .padding(.leading, -8)
    }
}
