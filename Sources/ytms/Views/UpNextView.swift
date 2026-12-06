import SwiftUI

/// The Up Next inspector: the queue, with the playing song marked. Click a song to jump to it.
struct UpNextView: View {
    @Environment(Player.self) private var player

    var body: some View {
        List {
            // A header, not navigationTitle: from the inspector that retitled the whole window.
            Section("Up Next") {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { i, item in
                    Button { player.start(i) } label: {
                        HStack(spacing: 10) {
                            ArtworkView(url: item.artworkURL)
                                .frame(width: 36, height: 36)
                                .clipShape(.rect(cornerRadius: 6))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).fontWeight(i == player.index ? .semibold : .regular)
                                Text(item.artist).font(.callout).foregroundStyle(.secondary)
                            }
                            .lineLimit(1)
                            Spacer()
                            if i == player.index {
                                Image(systemName: "speaker.wave.2.fill").foregroundStyle(.tint)
                                    .accessibilityLabel("Now playing")
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Remove from Queue", role: .destructive) { player.remove(atOffsets: [i]) }
                            .disabled(i == player.index)
                    }
                }
                .onMove { player.move(fromOffsets: $0, toOffset: $1) }
            }
        }
        .overlay {
            if player.queue.isEmpty {
                ContentUnavailableView("Nothing queued", systemImage: "list.bullet",
                                       description: Text("Songs you play show up here."))
            }
        }
    }
}
