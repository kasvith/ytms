import SwiftUI

/// Up Next, a glass panel beside the page: where the queue came from, the playing song, then
/// what plays next. Click a song to jump to it, drag to reorder.
struct UpNextView: View {
    var close: (() -> Void)?
    @Environment(Player.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Up Next").font(.system(size: 15, weight: .bold))
                    if let source = player.source {
                        Text("Playing from \(source)").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
                if let close {
                    Button("Close Up Next", systemImage: "xmark", action: close)
                        .labelStyle(.iconOnly)
                        .buttonStyle(GlyphButtonStyle(size: 28))
                }
            }
            .padding(EdgeInsets(top: 0, leading: 4, bottom: 10, trailing: 4))

            if let current = player.current {
                QueueRow(item: current, isCurrent: true)
            }
            UpcomingList()
        }
        .padding(14)
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay {
            if player.queue.isEmpty {
                ContentUnavailableView("Nothing queued", systemImage: "text.alignleft",
                                       description: Text("Songs you play show up here."))
            }
        }
        .modifier(PlayerSurface(cornerRadius: 24))
    }
}

/// The songs after the playing one. Offsets here start after it; the queue's start at its top.
private struct UpcomingList: View {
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
        .padding(.leading, -8)   // the list's own row inset, which listRowInsets leaves: rows line up with the playing one
    }
}

/// One song in the queue: cover, title, artist; bars on the playing one, a drag handle on the rest.
struct QueueRow: View {
    let item: QueueItem
    var isCurrent = false
    var showsHandle = false
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 10) {
            ArtworkView(url: item.artworkURL)
                .frame(width: isCurrent ? 36 : 34, height: isCurrent ? 36 : 34)
                .clipShape(.rect(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).fontWeight(isCurrent ? .semibold : .medium)
                Text(item.artist).font(.callout).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            if isCurrent {
                EqualizerBars(isPlaying: player.isPlaying)
            } else if showsHandle {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(6)
        .contentShape(.rect)
        .modifier(RowHighlight(isCurrent: isCurrent))
    }
}
