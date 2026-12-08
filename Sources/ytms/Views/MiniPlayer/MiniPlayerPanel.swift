import SwiftUI
import YTMKit

/// Under the cover in the mini player's tall form: Up Next or the lyrics, picked with a segmented
/// control. It sits on the cover blurred and darkened, so it draws dark and has no ground of its own.
struct MiniPlayerPanel: View {
    @Environment(Player.self) private var player
    @AppStorage("miniPlayerPanel") private var tab = MiniPlayerPanelTab.upNext
    @State private var extras = SongExtras()

    var body: some View {
        VStack(spacing: 10) {
            Picker("Show", selection: $tab) {
                Text("Up Next").tag(MiniPlayerPanelTab.upNext)
                Text("Lyrics").tag(MiniPlayerPanelTab.lyrics)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .tint(.white.opacity(0.22))   // the chosen tab a soft chip, not the accent, as in Now Playing
            switch tab {
            case .upNext: upNext
            case .lyrics: LyricsPanel(extras: extras, compact: true)
            }
        }
        .padding(EdgeInsets(top: 10, leading: 8, bottom: 10, trailing: 8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .controlSize(.small)
        .environment(\.colorScheme, .dark)
    }

    /// The songs after the playing one; a click plays one.
    @ViewBuilder private var upNext: some View {
        let upcoming = Array(player.queue.enumerated().dropFirst((player.index ?? -1) + 1))
        if upcoming.isEmpty {
            Text("Nothing up next")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 4) {
                HStack {
                    Spacer()
                    Button("Clear") { player.clearUpcoming() }
                        .buttonStyle(.plain)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
                List {
                    ForEach(upcoming, id: \.element.id) { i, item in
                        Button { player.start(i) } label: { MiniUpNextRow(item: item) }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                            .contextMenu {
                                Button("Remove from Queue", role: .destructive) { player.remove(atOffsets: [i]) }
                                Divider()
                                SongMenu(track: Track(item), showsAddToQueue: false, showsRating: false)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button("Remove", role: .destructive) { player.remove(atOffsets: [i]) }
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }
}
