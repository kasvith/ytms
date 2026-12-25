import SwiftUI
import YTMKit

/// A card to click, in the button that plays its song or opens its page: with its artists' names as links, which the
/// button's own label can't hold, and the lift. The links, and the tooltips of what's cut short, are made once the
/// pointer or the keyboard has been on the card, or for VoiceOver: made with every card, they slow a page of them.
struct CardLinks<Button: View>: View {
    let card: CardView
    /// Makes the button, its label the card it's given.
    @ViewBuilder let button: (CardView) -> Button
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    /// Stays once set: a name's menu can be open with the pointer gone from the card.
    @State private var wasReached = false

    init(_ card: CardView, @ViewBuilder button: @escaping (CardView) -> Button) {
        self.card = card
        self.button = button
    }

    var body: some View {
        card(isReached: wasReached || voiceOver || switchControl).modifier(CardHover(wasHovered: $wasReached))
    }

    /// An artist's or a playlist's card has no names to click: only the tooltips.
    @ViewBuilder private func card(isReached: Bool) -> some View {
        let parts = isReached ? card.item.nameParts : nil
        switch card.item {
        case .track, .album: NameLinks(parts: parts) { button(card.linked($0, wasReached: $wasReached)) }
        default: button(card.linked(parts.map { LinkedNames(parts: $0) }, wasReached: $wasReached))
        }
    }
}

private extension CardView {
    func linked(_ links: LinkedNames?, wasReached: Binding<Bool>) -> CardView {
        var card = self
        (card.links, card.wasReached) = (links, wasReached)
        return card
    }
}

/// Lifts a card a little under the pointer, with a springy settle.
struct CardHover: ViewModifier {
    /// Set once the pointer has been on the card.
    var wasHovered: Binding<Bool>?
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let lifted = hovering && !reduceMotion
        content
            // Only the lift: with all of the card in it, its texts fade as they become links.
            .animation(.spring(duration: 0.45, bounce: 0.4)) {
                $0.scaleEffect(lifted ? 1.025 : 1).offset(y: lifted ? -3 : 0)
            }
            .onRestingHover {
                hovering = $0
                if $0, let wasHovered, !wasHovered.wrappedValue { wasHovered.wrappedValue = true }
            }
    }
}

extension BrowseLink {
    /// What the name opens: an artist, or the podcast an episode is from (its "artist" to YouTube Music).
    var nameItem: ShelfItem? {
        guard let id = browseID, id.hasPrefix("MPSP") else { return artistItem }
        return .playlist(PlaylistCard(browseID: id, title: name, subtitle: "", thumbnails: []))
    }
}

extension [BrowseLink] {
    /// "Artist, Artist".
    var nameParts: [NamePart] {
        enumerated().flatMap { n, artist in
            (n > 0 ? [NamePart(text: ", ")] : []) + [NamePart(text: artist.name, item: artist.nameItem)]
        }
    }
}

extension ShelfItem {
    /// A card's subtitle in pieces, which joined are the subtitle again: its artists' names, and the rest ("Album", the
    /// year, a name with no page) with nothing to open.
    var nameParts: [NamePart] {
        switch self {
        case .track(let track) where track.note == nil: return track.artists.nameParts
        case .album(let album):
            let line = album.subtitle
            var parts: [NamePart] = [], rest = line.startIndex
            for artist in album.artists {
                guard let item = artist.nameItem,
                      let name = Self.wholeName(artist.name, in: line[rest...]) else { continue }
                if rest < name.lowerBound { parts.append(NamePart(text: String(line[rest..<name.lowerBound]))) }
                parts.append(NamePart(text: artist.name, item: item))
                rest = name.upperBound
            }
            return parts + (rest < line.endIndex ? [NamePart(text: String(line[rest...]))] : [])
        default: return [NamePart(text: subtitle)]
        }
    }

    /// Where `name` is in `line` as a name of its own, not as part of a longer word ("Al" in "Album").
    private static func wholeName(_ name: String, in line: Substring) -> Range<String.Index>? {
        func isWord(_ character: Character?) -> Bool { character.map { $0.isLetter || $0.isNumber } ?? false }
        var rest = line
        while let found = rest.range(of: name), !found.isEmpty {
            if !isWord(line[..<found.lowerBound].last), !isWord(line[found.upperBound...].first) { return found }
            rest = line[found.upperBound...]
        }
        return nil
    }
}
