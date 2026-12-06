import SwiftUI

/// Style B: a floating bar along the bottom of the content.
struct PlayerBar: View {
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 12) {
                Button { showsNowPlaying?.wrappedValue = true } label: {
                    ArtworkView(url: player.current?.artworkURL)
                        .frame(width: 46, height: 46)
                        .clipShape(.rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                    Text(player.lastError ?? player.current?.artist ?? "")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 0) {
                HStack(spacing: 14) { TransportButtons() }.toggleStyle(.button)
                HStack(spacing: 8) {
                    Text(timeText(player.position))
                    SeekBar()
                    Text("−\(timeText(max(0, player.duration - player.position)))")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .frame(width: 380)

            Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
                .toggleStyle(.button)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .frame(height: 72)
        .modifier(PlayerSurface(cornerRadius: 26))
        .padding(12)
    }
}

/// Style C: a card docked at the bottom of the sidebar.
struct SidebarPlayerCard: View {
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button { showsNowPlaying?.wrappedValue = true } label: {
                    ArtworkView(url: player.current?.artworkURL)
                        .frame(width: 44, height: 44)
                        .clipShape(.rect(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 1) {
                    Text(player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                    Text(player.lastError ?? player.current?.artist ?? "")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            SeekBar(thickness: 3)
            HStack { TransportButtons() }.toggleStyle(.button)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(10)
        .modifier(PlayerSurface(cornerRadius: 16))
        .padding(8)
    }
}
