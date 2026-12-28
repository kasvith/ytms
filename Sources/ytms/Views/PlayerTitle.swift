import SwiftUI

/// The song's title in the player. Where it's cut short, it moves along to its end once the pointer has rested on it,
/// and comes back: once each time it's pointed at. With Reduce Motion it stands still, and its tooltip has all of it.
struct PlayerTitle: View {
    let title: String
    /// It stands still too while the scrubber under it is dragged.
    var isScrubbing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPointed = false
    /// How much of the title is out of sight: known once it's pointed at.
    @State private var hidden: CGFloat = 0
    @State private var moved: CGFloat = 0

    var body: some View {
        let way = isPointed && !isScrubbing && !reduceMotion ? hidden : 0
        MovingTitle(title: title, isPointed: isPointed, hidden: $hidden, moved: moved)
            .helpWhereCut(title, isOn: reduceMotion)
            .onHover { isPointed = $0 }
            .onChange(of: title) { moved = 0 }
            .task(id: Move(title: title, way: way)) { await move(by: way) }
    }

    private struct Move: Equatable {
        let title: String, way: CGFloat
    }

    /// To the end at a reading pace. It's up to speed in a fifth of a second however far it goes: eased over the whole
    /// trip, a long title had hardly moved a second after the pointer came.
    static func trip(_ way: CGFloat) -> (curve: UnitCurve, seconds: Double) {
        let seconds = max(0.4, way / 40), ease = (0.03 / seconds).squareRoot()
        let start = UnitPoint(x: ease, y: 0), end = UnitPoint(x: 1 - ease, y: 1)
        return (.bezier(startControlPoint: start, endControlPoint: end), seconds)
    }

    private func move(by way: CGFloat) async {
        guard way > 0 else { return withAnimation(.easeOut(duration: 0.25)) { moved = 0 } }
        do {
            try await Task.sleep(for: .seconds(0.25))   // a pointer on its way elsewhere has gone by then
            let (curve, seconds) = Self.trip(way)
            withAnimation(.timingCurve(curve, duration: seconds)) { moved = way }
            try await Task.sleep(for: .seconds(seconds + 1.5))
            withAnimation(.easeInOut(duration: 0.4)) { moved = 0 }
        } catch {}   // the pointer left, or the next song came: that move is under way
    }
}

/// The title `moved` along: cut short with "…" where it starts, all of it behind faded ends on its way.
struct MovingTitle: View, Animatable {
    let title: String
    let isPointed: Bool
    @Binding var hidden: CGFloat
    var moved: CGFloat

    nonisolated var animatableData: CGFloat {
        get { moved }
        set { moved = newValue }
    }

    var body: some View {
        let startsRight = title.startsRight
        Text(title)
            .lineLimit(1)
            .opacity(moved > 0 ? 0 : 1)
            .overlay {
                if isPointed || moved > 0 {
                    GeometryReader { geometry in
                        let room = geometry.size
                        Text(title)
                            .fixedSize()
                            .onGeometryChange(for: CGFloat.self) { max(0, $0.size.width - room.width) } action: {
                                hidden = $0.rounded(.up)   // it stops on a whole pixel, where text is sharp
                            }
                            // Not `offset`, which goes from pixel to pixel: this slowly, that's seen as a stutter.
                            .visualEffect { [moved] text, _ in text.offset(x: startsRight ? moved : -moved) }
                            .frame(width: room.width, height: room.height,
                                   alignment: startsRight ? .trailing : .leading)
                            .mask { ends.scaleEffect(x: startsRight ? -1 : 1) }
                    }
                    .opacity(moved > 0 ? 1 : 0)
                }
            }
    }

    private var ends: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(14, moved))
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(14, max(0, hidden - moved)))
        }
    }
}

private extension String {
    /// Its first letter is Hebrew, Arabic or another that's written from the right, and so is the line.
    var startsRight: Bool {
        guard let first = unicodeScalars.first(where: \.properties.isAlphabetic)?.value else { return false }
        return [0x590..<0x900, 0xFB1D..<0xFE00, 0xFE70..<0xFF00].contains { $0.contains(first) }
    }
}
