import SwiftUI

/// Style A: the player lives in the toolbar. Transport buttons, then the "LCD" with the song.
struct TransportButtons: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Toggle("Shuffle", systemImage: "shuffle", isOn: $player.isShuffled)
            .toggleStyle(.button)
        Button("Previous", systemImage: "backward.fill", action: player.previous)
        Button(player.isPlaying ? "Pause" : "Play",
               systemImage: player.isPlaying ? "pause.fill" : "play.fill",
               action: player.togglePlay)
        Button("Next", systemImage: "forward.fill", action: player.next)
        Toggle("Repeat", systemImage: "repeat", isOn: $player.repeatAll)
            .toggleStyle(.button)
    }
}

/// The song now playing, with a thin progress line you can click to seek.
struct NowPlayingLCD: View {
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        HStack(spacing: 8) {
            Button { showsNowPlaying.wrappedValue = true } label: {
                ArtworkView(url: player.current?.artworkURL)
                    .frame(width: 28, height: 28)
                    .clipShape(.rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open Now Playing")
            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(player.fade == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 6)
        .frame(width: 360, height: 34)
        .overlay(alignment: .bottom) { SeekBar(thickness: 2).padding(.horizontal, 40) }
        .help(player.lastError ?? "")
    }

    private var title: String {
        guard let current = player.current else { return "ytms" }
        if let fade = player.fade, player.queue.indices.contains(fade.to), player.index != fade.to {
            return "\(current.title)  →  \(player.queue[fade.to].title)"
        }
        return current.title
    }

    private var subtitle: String {
        if let error = player.lastError { return error }
        if let fade = player.fade { return fade.length < 1 ? "Quick fade" : "Crossfading" }
        return player.current?.artist ?? "Nothing playing"
    }
}

/// The playback position as a thin line; click or drag along it to seek.
struct SeekBar: View {
    var thickness: CGFloat = 4
    @Environment(Player.self) private var player

    var body: some View {
        GeometryReader { geo in
            let fraction = player.duration > 0 ? min(1, player.position / player.duration) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(.primary).frame(width: geo.size.width * fraction)
            }
            .frame(height: thickness)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                guard player.duration > 0, geo.size.width > 0 else { return }
                player.seek(to: player.duration * min(1, max(0, value.location.x / geo.size.width)))
            })
        }
        .frame(height: thickness + 8)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Int(player.position)) of \(Int(player.duration)) seconds")
    }
}

/// "1:23" for a number of seconds.
func timeText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds)
    return "\(s / 60):" + String(format: "%02d", s % 60)
}

/// Album art, or a neutral tile while it loads.
struct ArtworkView: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Rectangle().fill(.quaternary)
        }
        .accessibilityHidden(true)
    }
}
