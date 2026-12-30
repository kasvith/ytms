import SwiftUI
import YTMKit

/// Now Playing's seek bar, with a gap where each chapter starts. Under the pointer it grows, a knob shows where the
/// song is, and a label says the chapter and time you'd land on. The small players have the plain `SeekBar`.
struct NowPlayingSeekBar: View {
    var scale: CGFloat = 1
    /// Where a drag would land, in seconds; nil when none is on.
    @Binding var dragTo: Double?
    @Environment(Player.self) private var player
    @Environment(\.chapters) private var chapters
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where along the bar the pointer is, 0...1; nil while it isn't on it.
    @State private var pointer: Double?

    var body: some View {
        let duration = player.duration
        let played = player.isLive ? 1 : duration > 0 ? min(1, max(0, (dragTo ?? player.position) / duration)) : 0
        let gaps = ChapterGaps(starts: duration > 0 ? chapters.dropFirst().map { $0.start / duration } : [])
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .leading) {
                gaps.fill(.quaternary)
                gaps.fill(.primary).mask(alignment: .leading) { Capsule().frame(width: width * played) }
            }
            .clipShape(.capsule)
            .frame(height: ((pointer == nil ? 6 : 10) * scale).rounded())
            .frame(maxHeight: .infinity)
            .overlay(alignment: .leading) {
                Circle().fill(.white)
                    .frame(width: 14, height: 14)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                    .offset(x: width * played - 7)
                    .opacity(pointer == nil ? 0 : 1)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: pointer == nil)
            .overlay(alignment: .topLeading) {
                if let pointer {
                    SeekLabel(chapter: chapters.playing(at: duration * pointer)?.title, time: duration * pointer)
                        .visualEffect { label, geo in   // over the pointer, and never past the bar's ends
                            label.offset(x: (width - geo.size.width) * pointer, y: -geo.size.height - 6)
                        }
                }
            }
        }
        .overlay {   // a drag on it never moves the window instead
            if duration > 0, !player.isLive { ScrubberMouse(onPoint: { pointer = $0 }, onChange: drag, onEnd: release) }
        }
        .frame(height: (14 * scale).rounded())
        .playbackPositionAccessibility(player, chapter: chapters.playing(at: player.position)?.title)
    }

    private func drag(to fraction: Double) {
        pointer = fraction
        dragTo = player.duration * fraction
    }

    private func release(at fraction: Double) {
        player.seek(to: player.duration * fraction)
        dragTo = nil
    }
}

/// A bar cut by 2 pt at each of `starts`, 0...1 along it.
private struct ChapterGaps: Shape {
    let starts: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path(), from = rect.minX
        for start in starts {
            let gap = rect.minX + rect.width * start
            path.addRect(CGRect(x: from, y: rect.minY, width: max(0, gap - 1 - from), height: rect.height))
            from = gap + 1
        }
        path.addRect(CGRect(x: from, y: rect.minY, width: max(0, rect.maxX - from), height: rect.height))
        return path
    }
}

/// Where a click on the seek bar would land.
private struct SeekLabel: View {
    let chapter: String?
    let time: Double

    var body: some View {
        HStack(spacing: 8) {
            if let chapter { Text(chapter).lineLimit(1) }
            Text(timeText(time)).monospacedDigit().foregroundStyle(chapter == nil ? .primary : .secondary).fixedSize()
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Color(white: 0.12).opacity(0.94), in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.16), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.4), radius: 9, y: 6)
        .allowsHitTesting(false)
    }
}
