import SwiftUI
import YTMKit

/// An artist's page, as in the design: their picture over a blur of their banner with Play and
/// Shuffle, Top songs beside their latest video, then their albums, singles, videos, and who fans
/// also like.
struct ArtistView: View {
    let browseID: String
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @State private var artist: ArtistPage?
    @State private var error: String?
    @State private var columns = 6

    var body: some View {
        ScrollView {
            if let artist {
                LazyVStack(alignment: .leading, spacing: 28) {
                    hero(artist)
                    HStack(alignment: .top, spacing: 28) {
                        if let top = artist.shelves.first, top.items.allSatisfy({ $0.track != nil }) {
                            topSongs(top.items.compactMap(\.track), all: artist.songsPlaylist)
                        }
                        if let videos = artist.shelves.first(where: \.isVideos), let video = videos.items.first?.track {
                            latest(video, in: videos)
                        }
                    }
                    ForEach(artist.shelves.dropFirst()) { shelf in
                        ShelfView(shelf: shelf, columns: columns)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 24)
                .onGeometryChange(for: Int.self) { max(3, Int(($0.size.width + 18) / 160)) } action: { columns = $0 }
            }
        }
        .overlay {
            if let error {
                ContentUnavailableView("Couldn't load this artist", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if artist == nil {
                ProgressView()
            }
        }
        .navigationTitle(artist?.name ?? "")
        .task(id: browseID) {
            do { artist = try await ytm.artist(browseID) } catch { self.error = error.localizedDescription }
        }
    }

    /// Their picture and name over a blur of their banner that fades into the page.
    private func hero(_ artist: ArtistPage) -> some View {
        HStack(alignment: .bottom, spacing: 22) {
            ArtworkView(url: artist.portrait.url(atLeast: 300) ?? artist.banner.url(atLeast: 300))
                .frame(width: 150, height: 150)
                .clipShape(.circle)
                .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text("Artist").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                Text(artist.name).font(.system(size: 44, weight: .heavy)).lineLimit(1).padding(.bottom, 10)
                HStack(spacing: 8) {
                    Button("Play", systemImage: "play.fill") { Task { await play(artist, shuffled: false) } }
                        .buttonStyle(.borderedProminent)
                    Button("Shuffle", systemImage: "shuffle") { Task { await play(artist, shuffled: true) } }
                        .buttonStyle(.bordered)
                        .tint(.primary)   // a plain pill, as in the design; the accent is Play's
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
        }
        .clipShape(.rect(cornerRadius: 22))
    }

    private func topSongs(_ tracks: [Track], all: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Top songs").font(.system(size: 17, weight: .bold))
                Spacer()
                if let all {
                    Button { page?.wrappedValue = .collection(all) } label: {
                        Text("See all").font(.callout.weight(.semibold)).padding(.horizontal, 12)
                    }
                    .buttonStyle(GlyphButtonStyle(size: 28, onGlass: true))
                }
            }
            ForEach(tracks) { track in
                Button { TrackActions.play(tracks, from: track, on: player, source: artist?.name) } label: {
                    ArtistSongRow(track: track)
                }
                .buttonStyle(.plain)
                .modifier(TrackActions(tracks: tracks, start: track))
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Their newest video, big, beside Top songs.
    private func latest(_ video: Track, in shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title = shelf.title { Text(title).font(.system(size: 17, weight: .bold)) }
            Button { TrackActions.play([video], from: video, on: player, source: artist?.name) } label: {
                CardView(item: .track(video), aspectRatio: 16 / 9)
            }
            .buttonStyle(.plain)
            .modifier(TrackActions(tracks: [video], start: video))
        }
        .frame(width: 340)
    }

    /// Every song of theirs (Top songs' "See all"), else just the top ones.
    private func play(_ artist: ArtistPage, shuffled: Bool) async {
        var tracks = artist.shelves.first?.items.compactMap(\.track) ?? []
        if let id = artist.songsPlaylist, let all = try? await ytm.collection(id).tracks, !all.isEmpty {
            tracks = all
        }
        guard !tracks.isEmpty else { return }
        if shuffled { player.isShuffled = true }
        player.play(tracks.map(QueueItem.init), startingAt: shuffled ? Int.random(in: tracks.indices) : 0,
                    from: artist.name)
    }
}

private extension Shelf {
    var isVideos: Bool { items.allSatisfy { $0.track?.isVideo == true } }
}

/// A song in Top songs: cover, title, length.
private struct ArtistSongRow: View {
    let track: Track
    @Environment(Player.self) private var player

    var body: some View {
        let isCurrent = player.current?.videoID == track.videoID
        HStack(spacing: 12) {
            ArtworkView(url: track.thumbnails.url(atLeast: 68))
                .frame(width: 34, height: 34)
                .clipShape(.rect(cornerRadius: 5))
            Text(track.title)
                .fontWeight(.medium)
                .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                .lineLimit(1)
            Spacer(minLength: 8)
            if let duration = track.duration {
                Text(timeText(duration)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 46)
        .contentShape(.rect)
        .modifier(RowHighlight(isCurrent: isCurrent))
    }
}
