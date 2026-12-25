import SwiftUI
import YTMKit

/// A piece of a line of names: a name with what it opens, a name with no page, or what's between two names.
struct NamePart: Equatable {
    let text: String
    var item: ShelfItem?

    var isSeparator: Bool { text == ", " || text == " • " }
}

/// Names on a line. Those with a page open it on a click, unless `isLinked` is off: in a list that scrolls, links were
/// a fifth of what a row costs to build.
struct NameLine: View {
    let parts: [NamePart]
    var isLinked = true

    var body: some View {
        let line = parts.map(\.text).joined()
        if isLinked, parts.count == 1, let item = parts[0].item {
            // One name, as in most rows: all of the text is the link. Looking up where names are drawn costs a row far
            // more, and with Keyboard navigation on every row has its links from the start.
            NameLink(name: line, item: item) { NameText(line: line) }.buttonStyle(LoneNameStyle(name: line))
        } else if isLinked, !parts.isEmpty {
            NameLinks(parts: parts) { links in
                // VoiceOver has the links; the text only for a name that isn't one.
                NameText(line: line, links: links)
                    .accessibilityHidden(parts.allSatisfy { $0.item != nil || $0.isSeparator })
            }
        } else {
            NameText(line: line)
        }
    }
}

/// Names as one text, links or not. So nothing moves as they become links under the pointer: they're spaced, cut short
/// and mixed with right-to-left names just as before.
struct NameText: View {
    let line: String
    var links: LinkedNames?

    var body: some View {
        text.readingLayout(of: line, isOn: links != nil) { texts in
            Color.clear.preference(key: LinkedLine.self, value: texts.first).allowsHitTesting(false)
            CutShortHelp(text: line, texts: texts)
        }
    }

    private var text: Text {
        guard let links else { return Text(verbatim: line) }
        return links.parts.enumerated().reduce(Text(verbatim: "")) { line, part in
            var name = Text(verbatim: part.element.text)
            if links.pointed == part.offset {
                name = name.underline()
                if links.isPressed { name = name.foregroundStyle(.primary.opacity(0.7)) }
            }
            return line + name.customAttribute(NamePlace(index: part.offset))
        }
    }
}

/// Makes the names in a `NameText` links: a clear button over each with a page. No link pointer: the page it opens
/// takes it away under the pointer, and SwiftUI then leaves the hand on for the whole window.
struct NameLinks<Names: View>: View {
    /// The line in pieces; nil while they're only text.
    let parts: [NamePart]?
    /// What has the `NameText`, given the links it's to draw: in the environment, each card would pay for them at rest.
    @ViewBuilder let names: (LinkedNames?) -> Names
    @State private var pointed: Int?
    @State private var isPressed = false

    var body: some View {
        names(parts.map { LinkedNames(parts: $0, pointed: pointed, isPressed: isPressed) })
            // Not `Text.LayoutKey`: a card at rest, its names only text, needn't work its texts' layouts out for it.
            .overlayPreferenceValue(LinkedLine.self) { line in
                if let parts, let line {
                    GeometryReader { view in
                        ForEach(Array(parts.enumerated()), id: \.offset) { n, part in
                            if let item = part.item { link(n, part.text, to: item, in: line, view) }
                        }
                    }
                }
            }
    }

    private func link(_ n: Int, _ name: String, to item: ShelfItem, in line: Text.LayoutKey.AnchoredLayout,
                      _ view: GeometryProxy) -> some View {
        let runs = line.layout.flatMap { $0 }.filter { $0[NamePlace.self] != nil }
        let its = runs.filter { $0[NamePlace.self]?.index == n }
        let boxes = (its.isEmpty ? runs.suffix(1) : its[...]).map(\.typographicBounds.rect)
        var box = boxes.dropFirst().reduce(boxes.first ?? .zero) { $0.union($1) }
        // Names with no room left are at the line's "…", for VoiceOver and the keyboard only: one after the other, or
        // they're told in no order.
        if its.isEmpty { box.origin.x += CGFloat(n) }
        let origin = view[line.origin]
        return NameLink(name: name, item: item) {
            Color.clear.contentShape(.rect)
                .help(line.layout.isTruncated ? (parts ?? []).map(\.text).joined() : "")
        }
        .buttonStyle(NameLinkStyle(isPointed: { pointed = $0 ? n : pointed == n ? nil : pointed },
                                   isPressed: $isPressed))
        .frame(width: box.width, height: box.height)
        .offset(x: origin.x + box.minX, y: origin.y + box.minY)
        .allowsHitTesting(!its.isEmpty)
    }
}

/// The button that opens a name's page. Now Playing steps aside for it.
private struct NameLink<Label: View>: View {
    let name: String
    let item: ShelfItem
    @ViewBuilder let label: Label
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        Button {
            guard let target = item.page else { return }
            showsNowPlaying?.wrappedValue = false
            page?.wrappedValue = target
        } label: { label }
        .accessibilityLabel(name)
        .accessibilityHint(item.opensHint)
        .contextMenu { LibraryMenu(item: item) }
    }
}

/// A name that's all of its line: underlined under the pointer, dimmed while it's pressed.
private struct LoneNameStyle: ButtonStyle {
    let name: String

    func makeBody(configuration: Configuration) -> some View { Name(name: name, configuration: configuration) }

    private struct Name: View {
        let name: String
        let configuration: Configuration
        @State private var isPointed = false

        var body: some View {
            configuration.label
                .underline(isPointed)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .helpWhereCut(name, isOn: isPointed)
                .onHover { isPointed = $0 }
        }
    }
}

/// One name of several: the text it's over is underlined, and dims.
private struct NameLinkStyle: ButtonStyle {
    let isPointed: (Bool) -> Void
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onHover(perform: isPointed)
            .onChange(of: configuration.isPressed) { isPressed = $1 }
    }
}

/// What a `NameText` draws while its names are links.
struct LinkedNames: Equatable {
    let parts: [NamePart]
    var pointed: Int?
    var isPressed = false
}

extension View {
    /// All of a text as its tooltip, where it's cut short ("…"): macOS's own, as on any control.
    func helpWhereCut(_ text: String, isOn: Bool = true) -> some View {
        readingLayout(of: text, isOn: isOn) { CutShortHelp(text: text, texts: $0) }
    }

    /// `overlay`, made from how a text is drawn, where `isOn`.
    ///
    /// A text's is read all the same where it would move under the pointer otherwise. Not every text's: that's half as
    /// much work again.
    @ViewBuilder fileprivate func readingLayout<Overlay: View>(
        of text: String, isOn: Bool, @ViewBuilder _ overlay: @escaping ([Text.LayoutKey.AnchoredLayout]) -> Overlay
    ) -> some View {
        if isOn || text.movesOnceRead {
            overlayPreferenceValue(Text.LayoutKey.self) { texts in if isOn { overlay(texts) } }
        } else {
            self
        }
    }
}

extension String {
    /// Cut short, a text that isn't all in Latin, Greek or Cyrillic letters is drawn a little differently once its
    /// layout is read: Arabic some 2 pt aside, Korean with another "…".
    var movesOnceRead: Bool {
        // From Hebrew on, but for more Latin and Greek letters, "•" and other marks.
        unicodeScalars.contains { $0.value >= 0x590 && !(0x1E00..<0x2C00).contains($0.value) }
    }
}

/// The tooltip of a text that's cut short. VoiceOver reads the whole text anyway.
private struct CutShortHelp: View {
    let text: String
    let texts: [Text.LayoutKey.AnchoredLayout]

    var body: some View {
        if texts.contains(where: \.layout.isTruncated) {
            Color.clear.contentShape(.rect).help(text).accessibilityHidden(true)
        }
    }
}

private extension ShelfItem {
    /// What a click on its name does, for VoiceOver.
    var opensHint: LocalizedStringKey {
        switch self {
        case .artist: "Shows the artist"
        case .playlist: "Shows the podcast"
        default: "Shows the album"
        }
    }
}

/// Where a `NameText` with links is drawn.
private struct LinkedLine: PreferenceKey {
    static var defaultValue: Text.LayoutKey.AnchoredLayout? { nil }
    static func reduce(value: inout Text.LayoutKey.AnchoredLayout?, nextValue: () -> Text.LayoutKey.AnchoredLayout?) {
        value = value ?? nextValue()
    }
}

/// Which of the names a stretch of text is.
private struct NamePlace: TextAttribute {
    let index: Int
}
