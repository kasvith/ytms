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

/// The song now playing, as in Music: cover, title and artist, a like button, and a thin
/// progress line along the bottom you can click to seek. Clicking the song opens Now Playing.
struct NowPlayingLCD: View {
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        HStack(spacing: 8) {
            Button(action: open) {
                ArtworkView(url: player.current?.artworkURL)
                    .frame(width: 34, height: 34)
                    .clipShape(.rect(cornerRadius: 9))   // concentric with the surface: 14 − the 5 pt inset
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open Now Playing")
            Button(action: open) {
                VStack(spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(player.fade == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Now Playing")
            LikeButton(videoID: player.current?.videoID)
                .buttonStyle(.borderless)
                .frame(width: 28, height: 28)
        }
        .padding(.horizontal, 5)
        .frame(width: 400, height: 44)
        .overlay(alignment: .bottom) {
            SeekBar(thickness: 2, height: 9)
                .padding(.leading, 47)
                .padding(.trailing, 41)
        }
        .modifier(PlayerSurface(cornerRadius: 14))
        .help(player.lastError ?? "")
    }

    private func open() { showsNowPlaying?.wrappedValue = true }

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

/// The toolbar group after the song: Lyrics (opens Now Playing on them), Up Next, Volume.
struct PlayerExtras: View {
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @AppStorage("nowPlayingTab") private var tab = NowPlayingTab.upNext
    @State private var showsVolume = false

    var body: some View {
        Button("Lyrics", systemImage: "quote.bubble") {
            tab = .lyrics
            showsNowPlaying?.wrappedValue = true
        }
        Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
            .keyboardShortcut("u", modifiers: [.command, .option])
        Button {
            showsVolume.toggle()
        } label: {
            Label {
                Text("Volume")
            } icon: {
                Image(systemName: "speaker.wave.3.fill", variableValue: Double(player.volume))
            }
        }
        .popover(isPresented: $showsVolume, arrowEdge: .bottom) {
            VolumeSlider().padding(14).frame(width: 220)
        }
    }
}

/// Quiet to loud, with a speaker at each end.
struct VolumeSlider: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 10) {
            Image(systemName: "speaker.fill").font(.caption).accessibilityHidden(true)
            Slider(value: $player.volume, in: 0...1) { Text("Volume") }
                .labelsHidden()
            Image(systemName: "speaker.wave.3.fill").font(.caption).accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
    }
}

/// Thumbs up: likes the song on YouTube Music, or takes the like back. Off while signed out.
struct LikeButton: View {
    let videoID: String?
    @Environment(Account.self) private var account

    var body: some View {
        let liked = videoID.map(account.likedIDs.contains) ?? false
        Button(liked ? "Remove from Liked Songs" : "Like",
               systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup") {
            guard let videoID else { return }
            Task { await account.setLiked(!liked, videoID: videoID) }
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(liked ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        .contentTransition(.symbolEffect(.replace))
        .disabled(videoID == nil || !account.isSignedIn)
    }
}

/// The playback position as a thin line; click or drag along it to seek.
struct SeekBar: View {
    var thickness: CGFloat = 4
    /// The strip you can click or drag in; the line is centred in it.
    var height: CGFloat?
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
        .frame(height: height ?? thickness + 8)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(timeText(player.position)) of \(timeText(player.duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: player.seek(to: min(player.duration, player.position + 10))
            case .decrement: player.seek(to: max(0, player.position - 10))
            @unknown default: break
            }
        }
    }
}

/// "1:23" for a number of seconds, "7:15:00" past an hour (DJ sets).
func timeText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
    return Duration.seconds(Int(seconds)).formatted(.time(pattern: pattern))
}

/// Album art, or a neutral tile while it loads.
struct ArtworkView: View {
    let url: URL?
    /// Shown if `url` fails: the size YouTube gave, when `url` asks for a bigger one that may not exist.
    var fallback: URL?

    var body: some View {
        AsyncImage(url: url?.unboxed) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else if phase.error != nil, let fallback {
                ArtworkView(url: fallback)
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .accessibilityHidden(true)
    }
}
