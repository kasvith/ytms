import SwiftUI

/// Style A: the player lives in the toolbar. Transport buttons, then the "LCD" with the song.
struct TransportButtons: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Button("Previous", systemImage: "backward.fill", action: player.previous)
        Button(player.isPlaying ? "Pause" : "Play",
               systemImage: player.isPlaying ? "pause.fill" : "play.fill",
               action: player.togglePlay)
            .keyboardShortcut(.space, modifiers: [])
        Button("Next", systemImage: "forward.fill", action: player.next)
        Toggle("Repeat", systemImage: "repeat", isOn: $player.repeatAll)
    }
}

/// The song now playing, with a thin progress line you can click to seek.
struct NowPlayingLCD: View {
    @Environment(Player.self) private var player

    var body: some View {
        HStack(spacing: 8) {
            ArtworkView(url: player.current?.artworkURL)
                .frame(width: 28, height: 28)
                .clipShape(.rect(cornerRadius: 5))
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
        .overlay(alignment: .bottom) { progress }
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

    private var progress: some View {
        GeometryReader { geo in
            let fraction = player.duration > 0 ? min(1, player.position / player.duration) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(.primary).frame(width: geo.size.width * fraction)
            }
            .frame(height: 2)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .contentShape(.rect)
            .onTapGesture { point in
                guard player.duration > 0 else { return }
                player.seek(to: player.duration * point.x / geo.size.width)
            }
        }
        .frame(height: 8)
        .padding(.horizontal, 40)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Int(player.position)) of \(Int(player.duration)) seconds")
    }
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
