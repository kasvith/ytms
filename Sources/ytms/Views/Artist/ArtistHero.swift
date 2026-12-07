import SwiftUI
import YTMKit

/// The head of an artist's page: their round picture and name over a blur of their banner that
/// fades into the page, with Play and Shuffle for every song of theirs, and their Radio.
struct ArtistHero: View {
    let artist: ArtistPage
    @Environment(Player.self) private var player
    @Environment(\.playOrigin) private var origin

    var body: some View {
        HStack(alignment: .bottom, spacing: 22) {
            ArtworkView(url: artist.portrait.url(atLeast: 300) ?? artist.banner.url(atLeast: 300))
                .frame(width: 150, height: 150)
                .clipShape(.circle)
                .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text("Artist").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                Text(artist.name).font(.system(size: 44, weight: .heavy)).lineLimit(1).padding(.bottom, 10)
                HStack(spacing: 8) {
                    Button("Play", systemImage: "play.fill", action: playAll)
                        .buttonStyle(.borderedProminent)
                    Group {
                        Button("Shuffle", systemImage: "shuffle", action: shuffleAll)
                        if artist.radio != nil {
                            Button("Radio", systemImage: "dot.radiowaves.left.and.right", action: startRadio)
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.primary)   // plain pills, as in the design; the accent is Play's
                }
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .fontWeight(.semibold)
            }
        }
        .padding(EdgeInsets(top: 0, leading: 24, bottom: 22, trailing: 24))
        .frame(maxWidth: .infinity, minHeight: 300, alignment: .bottomLeading)
        .background {
            Color.clear
                .overlay { ArtworkView(url: artist.banner.url(atLeast: 1000)) }
                .scaleEffect(1.4)
                .blur(radius: 30)
                .saturation(1.3)
                .brightness(-0.3)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.3), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
        }
        .clipShape(.rect(cornerRadius: 22))
    }

    private func playAll() {
        Task { await play(shuffled: false) }
    }

    private func shuffleAll() {
        Task { await play(shuffled: true) }
    }

    /// Their mix, as YouTube Music's Radio plays it; Autoplay keeps it going.
    private func startRadio() {
        guard let id = artist.radio else { return }
        Task {
            guard let tracks = try? await ytm.radio(playlistID: id), !tracks.isEmpty else { return }
            player.play(tracks.map(QueueItem.init), from: "\(artist.name) Radio", recording: origin)
        }
    }

    /// Every song of theirs (Top songs' "See all"), else just the top ones.
    private func play(shuffled: Bool) async {
        var tracks = artist.topSongs ?? []
        if let id = artist.songsPlaylist, let all = try? await ytm.collection(id).tracks, !all.isEmpty {
            tracks = all
        }
        guard !tracks.isEmpty else { return }
        if shuffled { player.isShuffled = true }
        player.play(tracks.map(QueueItem.init), startingAt: shuffled ? Int.random(in: tracks.indices) : 0,
                    from: artist.name, recording: origin)
    }
}
