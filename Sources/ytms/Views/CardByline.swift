import SwiftUI
import YTMKit

/// The line under a card's title, with its artists' names as links: "Artist, Artist", "Album • Queen • 1975".
struct CardByline: View {
    /// The line in pieces, as `parts(of:)` cuts it.
    let parts: [BrowseLink]
    let open: (ShelfItem) -> Void

    var body: some View {
        OneLine {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                if let item = Self.item(for: part) {
                    Button(part.name) { open(item) }
                        .buttonStyle(RowLinkStyle())
                        .accessibilityHint(item.isArtist ? "Shows the artist" : "Shows the podcast")
                        .contextMenu { LibraryMenu(item: item) }
                } else {
                    Text(part.name).accessibilityHidden(true)
                }
            }
        }
        .clipped()
        .contentShape(.rect)   // the names with no room left take no clicks beside the card
    }

    /// A card's subtitle in pieces, which joined are the subtitle again: each artist's name with their page, the rest
    /// (separators, "Album", the year, a name with no page) without one. Empty where there's nothing to link.
    static func parts(of item: ShelfItem) -> [BrowseLink] {
        let artists: [BrowseLink]
        switch item {
        case .track(let track) where track.note == nil: artists = track.artists
        case .album(let album): artists = album.artists
        default: return []
        }
        let line = item.subtitle
        var parts: [BrowseLink] = [], rest = line.startIndex
        for artist in artists where Self.item(for: artist) != nil {
            guard let name = wholeName(artist.name, in: line, from: rest) else { continue }
            if rest < name.lowerBound {
                parts.append(BrowseLink(name: String(line[rest..<name.lowerBound]), browseID: nil))
            }
            parts.append(artist)
            rest = name.upperBound
        }
        guard !parts.isEmpty else { return [] }
        if rest < line.endIndex { parts.append(BrowseLink(name: String(line[rest...]), browseID: nil)) }
        return parts
    }

    /// What a name opens: an artist, or the show an episode is from (YouTube Music lists it as the episode's artist).
    static func item(for link: BrowseLink) -> ShelfItem? {
        guard let id = link.browseID, id.hasPrefix("MPSP") else { return link.artistItem }
        return .playlist(PlaylistCard(browseID: id, title: link.name, subtitle: "", thumbnails: []))
    }

    /// Where `name` is in `line` as a name of its own, not as part of a longer word ("Al" in "Album").
    private static func wholeName(_ name: String, in line: String, from start: String.Index) -> Range<String.Index>? {
        func isWord(_ character: Character) -> Bool { character.isLetter || character.isNumber }
        var start = start
        while let found = line.range(of: name, range: start..<line.endIndex) {
            let before = found.lowerBound > line.startIndex ? line[line.index(before: found.lowerBound)] : " "
            let after = found.upperBound < line.endIndex ? line[found.upperBound] : " "
            if !isWord(before), !isWord(after) { return found }
            start = found.upperBound
        }
        return nil
    }
}

/// Texts one after another, cut short at the end as one text would be. An `HStack` shortens each of them instead.
private struct OneLine: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = sizes.reduce(0) { $0 + $1.width }
        return CGSize(width: min(width, proposal.width ?? width), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX
        for subview in subviews {
            let width = subview.sizeThatFits(.unspecified).width, room = max(0, bounds.maxX - x)
            subview.place(at: CGPoint(x: x, y: bounds.minY),
                          proposal: ProposedViewSize(width: min(width, room), height: bounds.height))
            // Nothing after one that's cut short: the next would only add its own "…".
            x = width > room ? bounds.maxX : x + width
        }
    }
}

/// A card's title and the line under it. `whole`, all their words, however many lines they take: taller than the text
/// that shows when that's cut short.
struct CardText: View {
    let item: ShelfItem
    /// A wide card's title has two lines: episodes differ only at its end ("… 621 with Anyasa").
    var titleLines = 1
    var alignment: HorizontalAlignment = .leading
    var hidesSubtitle = false
    var whole = false
    /// Opens what a name is a link to; nil where the names are only text.
    var open: ((ShelfItem) -> Void)?

    var body: some View {
        VStack(alignment: alignment, spacing: 5) {
            Text(item.title).fontWeight(.semibold).lineLimit(whole ? nil : titleLines)
                .accessibilityHidden(open != nil)   // over a card's button, which says it all: only the links are new
            if !hidesSubtitle {
                line.font(.callout).foregroundStyle(.secondary).lineLimit(whole ? nil : 1).padding(.top, -3)
            }
        }
    }

    @ViewBuilder private var line: some View {
        if let open, case let parts = CardByline.parts(of: item), !parts.isEmpty {
            CardByline(parts: parts, open: open)
        } else {
            Text(item.subtitle).accessibilityHidden(open != nil)
        }
    }
}

/// A card to click: a song's plays it (`play`), any other opens its page.
struct CardButton: View {
    let item: ShelfItem
    var size: CGFloat?
    var aspectRatio: CGFloat = 1
    var alignment: HorizontalAlignment = .leading
    var hidesSubtitle = false
    /// Plays the song. Its menu and drag are the caller's (`TrackActions`).
    var play: (() -> Void)?

    var body: some View {
        VStack {   // one view, whichever kind: keeps a lazy grid's fast path
            if let play {
                Button(action: play) { card }.buttonStyle(.plain)
            } else {
                PageLink(item: item) { card }
            }
        }
        .modifier(CardLinks(item: item, titleLines: card.titleLines, alignment: alignment,
                            hidesSubtitle: hidesSubtitle, play: play))
    }

    private var card: CardView {
        CardView(item: item, size: size, aspectRatio: aspectRatio, alignment: alignment, hidesSubtitle: hidesSubtitle,
                 lifts: false)
    }
}

/// On a card that's a button (`CardView` with `lifts` off): its artists' names as links, the tooltip for text that's
/// cut short, and the lift.
///
/// A button's label can't hold other buttons, so the links are in a copy of the text, over the card's own. Made with
/// every card, they'd more than double what a page of cards costs to open: it's made once the pointer has been on the
/// card, or for VoiceOver.
struct CardLinks: ViewModifier {
    let item: ShelfItem
    var titleLines = 1
    var alignment: HorizontalAlignment = .leading
    var hidesSubtitle = false
    /// What a click beside the names does, as on the rest of the card; nil opens its page.
    var play: (() -> Void)?
    /// Whether to lift under the pointer; off where the caller does it, with something of its own over the card.
    var lifts = true
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.alwaysLinksCards) private var always
    /// Stays once set: a name's menu can be open with the pointer gone from the card.
    @State private var wasHovered = false

    func body(content: Content) -> some View {
        let isOver = wasHovered || voiceOver || switchControl || always
        content
            .environment(\.cardTextIsCovered, isOver)
            .overlay(alignment: Alignment(horizontal: .center, vertical: .cardText)) { if isOver { text } }
            .modifier(CardHover(isOn: lifts, wasHovered: $wasHovered))
    }

    @ViewBuilder private var text: some View {
        let text = CardText(item: item, titleLines: titleLines, alignment: alignment, hidesSubtitle: hidesSubtitle,
                            open: open)
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
            .cutShortTooltip(title: item.title, line: hidesSubtitle ? "" : item.subtitle) {
                CardText(item: item, alignment: alignment, hidesSubtitle: hidesSubtitle, whole: true)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .onTapGesture { if let play { play() } else { open(item) } }
        if play == nil {
            text.contextMenu { LibraryMenu(item: item) }   // a song's is around the whole card (`TrackActions`)
        } else {
            text
        }
    }

    private func open(_ item: ShelfItem) {
        guard let target = item.page else { return }
        showsNowPlaying?.wrappedValue = false
        page?.wrappedValue = target
    }
}

extension EnvironmentValues {
    /// The card's text is under `CardLinks`' copy of it: unseen, but still what its button is called.
    @Entry var cardTextIsCovered = false
    /// Cards have their links without the pointer on them: for tests, which have none.
    @Entry var alwaysLinksCards = false
}

extension VerticalAlignment {
    private enum CardTextTop: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[.top] }
    }
    /// The top of a card's text, where `CardLinks` puts its copy.
    static let cardText = VerticalAlignment(CardTextTop.self)
}
