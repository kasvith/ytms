import SwiftUI
import YTMKit

/// The one YouTube Music client the app shares.
let ytm = YTMClient()

extension [Thumbnail] {
    /// The smallest thumbnail at least `pixels` wide, else the largest there is.
    func url(atLeast pixels: Int) -> URL? {
        let sorted = self.sorted { $0.width < $1.width }
        return (sorted.first { $0.width >= pixels } ?? sorted.last)?.url
    }
}

extension QueueItem {
    init(_ track: Track) {
        self.init(videoID: track.videoID, title: track.title,
                  artist: track.artists.map(\.name).joined(separator: ", "),
                  albumID: track.album?.browseID,
                  artworkURL: track.thumbnails.url(atLeast: 120),
                  duration: track.duration)
    }
}

extension ShelfItem: Identifiable {
    public var id: String {
        switch self {
        case .track(let t): "t" + t.videoID
        case .album(let a): "a" + a.browseID
        case .playlist(let p): "p" + p.browseID
        case .artist(let a): "r" + a.browseID
        }
    }

    var track: Track? { if case .track(let t) = self { t } else { nil } }

    var title: String {
        switch self {
        case .track(let t): t.title
        case .album(let a): a.title
        case .playlist(let p): p.title
        case .artist(let a): a.name
        }
    }

    var subtitle: String {
        switch self {
        case .track(let t): t.artists.map(\.name).joined(separator: ", ")
        case .album(let a): a.subtitle
        case .playlist(let p): p.subtitle
        case .artist(let a): a.subtitle
        }
    }

    var thumbnails: [Thumbnail] {
        switch self {
        case .track(let t): t.thumbnails
        case .album(let a): a.thumbnails
        case .playlist(let p): p.thumbnails
        case .artist(let a): a.thumbnails
        }
    }

    var isArtist: Bool { if case .artist = self { true } else { false } }
}

/// Plays `tracks` from `start`, and offers Play Next / Add to Queue on right-click.
struct TrackActions: ViewModifier {
    let tracks: [Track]
    let start: Track
    @Environment(Player.self) private var player

    func body(content: Content) -> some View {
        content.contextMenu {
            Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                player.playNext([QueueItem(start)])
            }
            Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
                player.addToQueue([QueueItem(start)])
            }
        }
    }

    static func play(_ tracks: [Track], from start: Track, on player: Player) {
        player.play(tracks.map(QueueItem.init), startingAt: tracks.firstIndex(of: start) ?? 0)
    }
}

/// A square (round for artists) card with a title and subtitle under it.
struct CardView: View {
    let item: ShelfItem
    var size: CGFloat = 160

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ArtworkView(url: item.thumbnails.url(atLeast: Int(size * 2)))
                .frame(width: size, height: size)
                .clipShape(item.isArtist ? AnyShape(Circle()) : AnyShape(.rect(cornerRadius: 8)))
            Text(item.title).fontWeight(.medium).lineLimit(1)
            Text(item.subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: size, alignment: .leading)
    }
}

/// One song as a row: art, title, artists, length.
struct TrackRow: View {
    let track: Track
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 10) {
            ArtworkView(url: track.thumbnails.url(atLeast: 80))
                .frame(width: 40, height: 40)
                .clipShape(.rect(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .fontWeight(.medium)
                    .foregroundStyle(player.current?.videoID == track.videoID
                                     ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                Text(track.artists.map(\.name).joined(separator: ", "))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if track.isExplicit {
                Image(systemName: "e.square.fill").foregroundStyle(.secondary).accessibilityLabel("Explicit")
            }
            if let duration = track.duration {
                Text(timeText(duration)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .contentShape(.rect)
    }
}

/// A heading and a horizontal row: song shelves as a grid of rows (like Quick picks), the rest as cards.
struct ShelfView: View {
    let shelf: Shelf
    @Environment(Player.self) private var player

    var body: some View {
        let tracks = shelf.items.compactMap(\.track)
        VStack(alignment: .leading, spacing: 10) {
            if let title = shelf.title {
                Text(title).font(.title2.bold())
            }
            ScrollView(.horizontal) {
                if tracks.count == shelf.items.count {
                    LazyHGrid(rows: Array(repeating: GridItem(.fixed(48), spacing: 6), count: min(4, tracks.count)),
                              spacing: 24) {
                        ForEach(tracks) { track in
                            Button { TrackActions.play(tracks, from: track, on: player) } label: {
                                TrackRow(track: track).frame(width: 320)
                            }
                            .buttonStyle(.plain)
                            .modifier(TrackActions(tracks: tracks, start: track))
                        }
                    }
                } else {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(shelf.items) { item in
                            VStack {   // one view per item, whichever kind: keeps the lazy stack's fast path
                                if let track = item.track {
                                    Button { TrackActions.play(tracks, from: track, on: player) } label: {
                                        CardView(item: item)
                                    }
                                    .buttonStyle(.plain)
                                    .modifier(TrackActions(tracks: tracks, start: track))
                                } else {
                                    CardView(item: item)   // album, playlist and artist pages come next
                                }
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.never)
        }
    }
}
