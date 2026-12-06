import SwiftUI

/// The Up Next inspector: where the queue came from, the playing song, then what plays next.
/// Click a song to jump to it, drag to reorder.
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
                        .buttonStyle(.borderless)
                        .buttonBorderShape(.circle)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            if let current = player.current {
                QueueRow(item: current, isCurrent: true)
                    .padding(.horizontal, 12)
            }
            UpcomingList()
        }
        .overlay {
            if player.queue.isEmpty {
                ContentUnavailableView("Nothing queued", systemImage: "list.bullet",
                                       description: Text("Songs you play show up here."))
            }
        }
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
        List {
            Section {
                ForEach(upcoming, id: \.element.id) { i, item in
                    Button { player.start(i) } label: {
                        QueueRow(item: item, showsHandle: true)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Remove from Queue", role: .destructive) { player.remove(atOffsets: [i]) }
                    }
                }
                .onMove { source, destination in
                    player.move(fromOffsets: IndexSet(source.map { $0 + base }), toOffset: destination + base)
                }
            } header: {
                if !upcoming.isEmpty { Text("Next") }
            } footer: {
                if more > 0 { Text("and \(more) more").foregroundStyle(.secondary) }
            }
        }
        .scrollContentBackground(.hidden)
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
                .frame(width: 36, height: 36)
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
                Image(systemName: "line.2.horizontal")
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(6)
        .contentShape(.rect)
        .modifier(RowHighlight(isCurrent: isCurrent))
    }
}
