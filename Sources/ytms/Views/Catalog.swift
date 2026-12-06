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
                  duration: track.duration, isVideo: track.isVideo)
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

    /// The page a card opens; nil for songs, which play.
    var page: SidebarItem? {
        switch self {
        case .album(let a): .collection(a.browseID)
        case .playlist(let p): .collection(p.browseID)
        case .artist(let a): .artist(a.browseID)
        case .track: nil
        }
    }
}

/// A card that opens its album, playlist or artist.
struct PageLink<Label: View>: View {
    let item: ShelfItem
    @ViewBuilder let label: Label
    @Environment(\.page) private var page

    var body: some View {
        Button(action: open) { label }
            .buttonStyle(.plain)
    }

    private func open() {
        if let target = item.page { page?.wrappedValue = target }
    }
}

/// Plays `tracks` from `start`, and puts the song menu on right-click.
struct TrackActions: ViewModifier {
    let tracks: [Track]
    let start: Track

    func body(content: Content) -> some View {
        content.contextMenu { SongMenu(track: start) }
    }

    static func play(_ tracks: [Track], from start: Track, on player: Player, source: String? = nil) {
        player.play(tracks.map(QueueItem.init), startingAt: tracks.firstIndex(of: start) ?? 0, from: source)
    }
}

/// A song's menu, on right-click and behind "…": queue it, like it, copy or share its link.
struct SongMenu: View {
    let track: Track
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(\.page) private var page

    var body: some View {
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
            player.playNext([QueueItem(track)])
        }
        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
            player.addToQueue([QueueItem(track)])
        }
        if let album = track.album?.browseID {
            Button("Go to Album", systemImage: "square.stack") { page?.wrappedValue = .collection(album) }
        }
        if account.isSignedIn {
            Divider()
            let liked = account.likedIDs.contains(track.videoID)
            Button(liked ? "Remove from Liked Songs" : "Like",
                   systemImage: liked ? "hand.thumbsup.slash" : "hand.thumbsup") {
                Task { await account.setLiked(!liked, videoID: track.videoID) }
            }
        }
        Divider()
        let link = URL(string: "https://music.youtube.com/watch?v=\(track.videoID)")!
        Button("Copy Link", systemImage: "link") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(link.absoluteString, forType: .string)
        }
        ShareLink(item: link)
    }
}

/// A square card (round for artists) with a title and subtitle under it. A video's 16:9 picture
/// sits in the square over a blurred copy of itself, with its length in the corner.
struct CardView: View {
    let item: ShelfItem
    /// A fixed width; nil fills the grid column.
    var size: CGFloat?
    /// Width over height of the picture: square, or 16:9 for a video shown big.
    var aspectRatio: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Color.clear
                .aspectRatio(aspectRatio, contentMode: .fit)
                .overlay { art }
                .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 8)))
            Text(item.title).fontWeight(.semibold).lineLimit(1)
            Text(item.subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1).padding(.top, -3)
        }
        .frame(width: size)
        .modifier(CardHover())
    }

    @ViewBuilder private var art: some View {
        let url = item.thumbnails.url(atLeast: 400)
        // A video's own 16:9 picture: YouTube Music often lists it as a square crop.
        if let track = item.track, track.isVideo {
            let url = URL(string: "https://i.ytimg.com/vi/\(track.videoID)/mqdefault.jpg")
            // Each layer bounded by Color.clear: a filled image draws past its own frame.
            ZStack {
                Color.clear
                    .overlay { ArtworkView(url: url) }
                    .scaleEffect(1.3)
                    .blur(radius: 16)
                    .brightness(-0.25)
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { ArtworkView(url: url) }
                    .clipped()
            }
            .background(.black)
            .overlay(alignment: .bottomTrailing) {
                if let duration = item.track?.duration {
                    Text(timeText(duration))
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(.black.opacity(0.65), in: .rect(cornerRadius: 5))
                        .padding(6)
                }
            }
        } else {
            ArtworkView(url: url)
        }
    }
}

/// Lifts a card a little under the pointer, with a springy settle.
struct CardHover: ViewModifier {
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            // Only the card's own frame takes the pointer (and clicks): its filled picture runs past
            // it, invisibly once clipped, and stole the hover from the card before.
            .contentShape(.rect)
            .scaleEffect(hovering && !reduceMotion ? 1.025 : 1)
            .offset(y: hovering && !reduceMotion ? -3 : 0)
            .animation(.spring(duration: 0.45, bounce: 0.4), value: hovering)
            .onHover { hovering = $0 }
    }
}

/// One song as a row: cover (with bars while it plays), title, artist and album, length.
struct TrackRow: View {
    let track: Track
    @Environment(Player.self) private var player

    var body: some View {
        let isCurrent = player.current?.videoID == track.videoID
        HStack(spacing: 11) {
            ArtworkView(url: track.thumbnails.url(atLeast: 80))
                .frame(width: 40, height: 40)
                .overlay {
                    if isCurrent {
                        Color.black.opacity(0.5).overlay { EqualizerBars(isPlaying: player.isPlaying) }
                    }
                }
                .clipShape(.rect(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 1) {
                Text(track.title)
                    .fontWeight(.medium)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                Text(([track.artists.map(\.name).joined(separator: ", ")] + [track.album?.name].compactMap { $0 })
                        .joined(separator: " · "))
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
        .padding(.horizontal, 6)
        .frame(height: 52)
        .contentShape(.rect)
        .modifier(RowHighlight(isCurrent: isCurrent))
    }
}

/// A Home shelf in one of three looks: songs as rows three across (Quick picks) with Play All,
/// mixes as wide cards, anything else as one row of square cards that See All opens out.
struct ShelfView: View {
    let shelf: Shelf
    /// A small line above the title (Home's greeting).
    var eyebrow: String?
    var columns = 6
    @Environment(Player.self) private var player
    @State private var expanded = false

    var body: some View {
        let tracks = shelf.items.compactMap(\.track)
        let songs = !tracks.isEmpty && tracks.count == shelf.items.count && !tracks.allSatisfy(\.isVideo)
        VStack(alignment: .leading, spacing: songs ? 6 : 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    if let eyebrow {
                        Text(eyebrow).font(.callout).textCase(.uppercase).kerning(0.7).foregroundStyle(.secondary)
                    }
                    if let title = shelf.title {
                        Text(title).font(.system(size: 22, weight: .bold))
                    }
                }
                Spacer()
                if songs {
                    Button("Play All", systemImage: "play.fill") {
                        TrackActions.play(tracks, from: tracks[0], on: player, source: shelf.title)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                } else if !isMixes, shelf.items.count > columns {
                    Button { withAnimation(.smooth) { expanded.toggle() } } label: {
                        Text(expanded ? "Show less" : "See all")
                            .font(.callout.weight(.semibold))
                            .padding(.horizontal, 12)
                    }
                    .buttonStyle(GlyphButtonStyle(size: 28, onGlass: true))   // plain glass: not the accent
                }
            }
            .controlSize(.small)
            if songs {
                songRows(tracks)
            } else if isMixes {
                mixes
            } else {
                cards(tracks)
            }
        }
    }

    /// Mixed for you: playlists named "… Mix".
    private var isMixes: Bool {
        shelf.items.allSatisfy { item in
            if case .playlist(let p) = item { p.title.localizedCaseInsensitiveContains("mix") } else { false }
        }
    }

    private func songRows(_ tracks: [Track]) -> some View {
        ScrollView(.horizontal) {
            LazyHGrid(rows: Array(repeating: GridItem(.fixed(52), spacing: 0), count: min(3, tracks.count)),
                      spacing: 16) {
                ForEach(tracks) { track in
                    Button { TrackActions.play(tracks, from: track, on: player, source: shelf.title) } label: {
                        TrackRow(track: track)
                    }
                    .buttonStyle(.plain)
                    .modifier(TrackActions(tracks: tracks, start: track))
                    .containerRelativeFrame(.horizontal, count: 3, spacing: 16)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.never)
    }

    private var mixes: some View {
        let count = max(2, columns - 1)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: count), spacing: 16) {
            ForEach(shelf.items.prefix(count)) { item in
                PageLink(item: item) { mix(item) }
            }
        }
    }

    private func mix(_ item: ShelfItem) -> some View {
        Color.clear
            .frame(height: 120)
            .overlay { ArtworkView(url: item.thumbnails.url(atLeast: 400)) }
            .overlay {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                Text(item.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .padding(12)
            }
            .clipShape(.rect(cornerRadius: 14))
            .shadow(color: .black.opacity(0.3), radius: 12, y: 10)
            .modifier(CardHover())
    }

    private func cards(_ tracks: [Track]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18), count: columns),
                  alignment: .leading, spacing: 18) {
            ForEach(expanded ? shelf.items : Array(shelf.items.prefix(columns))) { item in
                VStack {   // one view per item, whichever kind: keeps the lazy grid's fast path
                    if let track = item.track {
                        Button { TrackActions.play(tracks, from: track, on: player, source: shelf.title) } label: {
                            CardView(item: item)
                        }
                        .buttonStyle(.plain)
                        .modifier(TrackActions(tracks: tracks, start: track))
                    } else {
                        PageLink(item: item) { CardView(item: item) }
                    }
                }
            }
        }
    }
}
