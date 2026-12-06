import SwiftUI

extension EnvironmentValues {
    /// Whether Now Playing covers the window. Anything showing the artwork can open it.
    @Entry var showsNowPlaying: Binding<Bool>?
}

extension URL {
    /// Video thumbnails come as hqdefault: 4:3, the 16:9 picture between black bars, which a square crop
    /// keeps. mqdefault is the same picture without them (320×180).
    var unboxed: URL {
        guard host == "i.ytimg.com", pathComponents.count == 4, pathComponents[1] == "vi",
              ["hqdefault.jpg", "sddefault.jpg", "default.jpg"].contains(pathComponents[3]) else { return self }
        return URL(string: "https://i.ytimg.com/vi/\(pathComponents[2])/mqdefault.jpg") ?? self
    }

    /// YouTube's artwork URLs carry their size (`=w120-h120…`); ask for a bigger one.
    func artwork(size: Int) -> URL {
        // Video thumbnails come as hqdefault, 480×360 with the picture letterboxed; maxresdefault is 1280×720.
        if host == "i.ytimg.com", size > 480, pathComponents.count == 4, pathComponents[1] == "vi" {
            return URL(string: "https://i.ytimg.com/vi/\(pathComponents[2])/maxresdefault.jpg") ?? self
        }
        let string = absoluteString
        guard let range = string.range(of: #"=w\d+-h\d+"#, options: .regularExpression) else { return self }
        return URL(string: string.replacingCharacters(in: range, with: "=w\(size)-h\(size)")) ?? self
    }
}

/// Full-window Now Playing: the artwork blurred and slowly drifting behind everything, the cover,
/// the controls, and Up Next beside them.
struct NowPlayingView: View {
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        let art = player.current?.artworkURL?.artwork(size: 1200)
        HStack(alignment: .center, spacing: 48) {
            VStack(spacing: 22) {
                ArtworkView(url: art, fallback: player.current?.artworkURL)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 440, maxHeight: 440)
                    .clipShape(.rect(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.45), radius: 30, y: 16)
                    .scaleEffect(player.isPlaying ? 1 : 0.92)
                    .animation(.spring(duration: 0.5, bounce: 0.3), value: player.isPlaying)
                VStack(spacing: 4) {
                    Text(player.current?.title ?? "Nothing playing").font(.title.bold())
                    Text(player.current?.artist ?? "").font(.title3).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .lineLimit(2)
                VStack(spacing: 4) {
                    SeekBar(thickness: 5)
                    HStack {
                        Text(timeText(player.position))
                        Spacer()
                        Text("−\(timeText(max(0, player.duration - player.position)))")
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: 440)
                HStack(spacing: 26) { TransportButtons() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .font(.title2)
                    .controlSize(.large)
            }
            .frame(maxWidth: .infinity)

            UpNextView()
                .scrollContentBackground(.hidden)
                .frame(width: 340)
                .padding(.vertical, 12)
                .background(.black.opacity(0.18), in: .rect(cornerRadius: 18))
        }
        .padding(48)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A background, not a ZStack sibling: the filled artwork is taller than the window, and as a
        // sibling it made the whole view taller, pushing the close button off the top.
        .background { LivingArtwork(url: art) }
        // Centred at the top, under the title bar: clear of the traffic lights, and in full screen too.
        .overlay(alignment: .top) {
            Button("Close Now Playing", systemImage: "chevron.down") { showsNowPlaying?.wrappedValue = false }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .font(.title2)
                .foregroundStyle(.white)
                .padding(.top, 8)
                .keyboardShortcut(.cancelAction)
        }
        .tint(.white)
    }
}

/// The artwork, blurred and saturated, drifting slowly; a still blur with Reduce Motion.
private struct LivingArtwork: View {
    let url: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Color.clear.overlay {   // sized by the window, whatever the artwork's own size
                ArtworkView(url: url)
                    .scaleEffect(1.6 + 0.08 * sin(t / 9))
                    .rotationEffect(.degrees(6 * sin(t / 13)))
                    .offset(x: 40 * sin(t / 11), y: 30 * cos(t / 15))
                    .blur(radius: 70)
                    .saturation(1.4)
            }
        }
        .overlay { Color.black.opacity(0.32) }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
