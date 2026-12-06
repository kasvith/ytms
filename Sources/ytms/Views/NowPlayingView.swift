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

/// Now Playing's right-hand panel.
enum NowPlayingTab: String, CaseIterable, Identifiable {
    case upNext, lyrics, related
    var id: Self { self }
    var title: LocalizedStringKey {
        switch self {
        case .upNext: "Up Next"
        case .lyrics: "Lyrics"
        case .related: "Related"
        }
    }
}

/// Full-window Now Playing: the artwork blurred and slowly drifting behind everything; the cover
/// with the song's controls under it; Up Next, Lyrics or Related beside it.
struct NowPlayingView: View {
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @Environment(\.openWindow) private var openWindow
    @AppStorage("nowPlayingTab") private var tab = NowPlayingTab.upNext

    var body: some View {
        let art = player.current.flatMap { $0.isVideo ? $0.videoArtwork : $0.artworkURL?.artwork(size: 1200) }
        VStack(spacing: 0) {
            header
            HStack(spacing: 48) {
                PlayerColumn(art: art)
                    .frame(maxWidth: .infinity)
                panel
                    .frame(width: 380)
                    .frame(maxHeight: .infinity)
                    .background(.black.opacity(0.24), in: .rect(cornerRadius: 18))
            }
            .padding(.top, 6)
            .padding(.leading, 56)
            .padding(.trailing, 40)
            .padding(.bottom, 36)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A background, not a ZStack sibling: the filled artwork is taller than the window, and as a
        // sibling it made the whole view taller, pushing the header off the top.
        .background { LivingArtwork(url: art) }
    }

    /// In the title bar, after the window's buttons: close, the panel's tabs, Mini Player.
    private var header: some View {
        HStack(spacing: 10) {
            Button("Close Now Playing", systemImage: "chevron.down") { showsNowPlaying?.wrappedValue = false }
                .keyboardShortcut(.cancelAction)
            Spacer()
            Button("Mini Player", systemImage: "pip") { openWindow(id: "mini") }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .overlay {
            Picker("Show", selection: $tab) {
                ForEach(NowPlayingTab.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.large)
            .fixedSize()
        }
        .padding(.leading, 84)   // clear of the close, minimise and zoom buttons
        .padding(.trailing, 14)
        .frame(height: 52)
    }

    @ViewBuilder private var panel: some View {
        switch tab {
        case .upNext:
            VStack(alignment: .leading, spacing: 0) {
                if let source = player.source {
                    Text("Playing from \(source)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                }
                UpNextList()
            }
        case .lyrics:
            ContentUnavailableView("No lyrics yet", systemImage: "quote.bubble",
                                   description: Text("Lyrics from YouTube Music show here when it has them."))
        case .related:
            ContentUnavailableView("Nothing related yet", systemImage: "square.grid.2x2",
                                   description: Text("Songs and artists like this one show here."))
        }
    }
}

/// The cover (16:9 for a video), then title and artist with Like and More, the seek bar, the
/// transport and the volume, all as wide as the cover.
private struct PlayerColumn: View {
    let art: URL?
    @Environment(Player.self) private var player

    var body: some View {
        let isVideo = player.current?.isVideo ?? false
        let width: CGFloat = isVideo ? 600 : 380
        VStack(spacing: 16) {
            ArtworkView(url: art, fallback: player.current?.artworkURL)
                .frame(width: width, height: isVideo ? 338 : 380)
                .clipShape(.rect(cornerRadius: 12))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 24)
                .scaleEffect(player.isPlaying ? 1 : 0.94)
                .animation(.spring(duration: 0.5, bounce: 0.3), value: player.isPlaying)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing playing")
                        .font(.system(size: 22, weight: .bold))
                    Text(player.current?.artist ?? "")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                LikeButton(videoID: player.current?.videoID)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .foregroundStyle(.white)
                MoreMenu(item: player.current)
            }
            .padding(.top, 6)
            .frame(width: width)
            VStack(spacing: 3) {
                SeekBar(thickness: 6, height: 14)
                HStack {
                    Text(timeText(player.position))
                    Spacer()
                    Text("−\(timeText(max(0, player.duration - player.position)))")
                }
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .frame(width: width)
            Transport()
            VolumeSlider()
                .frame(width: isVideo ? 300 : 240)
        }
    }
}

/// Now Playing's transport: big Previous, Play/Pause on glass, Next; Shuffle and Repeat at the ends.
private struct Transport: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 22) {
            Toggle("Shuffle", systemImage: "shuffle", isOn: $player.isShuffled)
                .font(.system(size: 18))
                .frame(width: 38, height: 38)
                .foregroundStyle(player.isShuffled ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
            Button("Previous", systemImage: "backward.fill", action: player.previous)
                .font(.system(size: 26))
                .frame(width: 48, height: 48)
            Button(player.isPlaying ? "Pause" : "Play",
                   systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                   action: player.togglePlay)
                .font(.system(size: 28))
                .frame(width: 62, height: 62)
                .glassEffect(.regular.interactive(), in: .circle)
                .contentTransition(.symbolEffect(.replace))
            Button("Next", systemImage: "forward.fill", action: player.next)
                .font(.system(size: 26))
                .frame(width: 48, height: 48)
            Toggle("Repeat", systemImage: "repeat", isOn: $player.repeatAll)
                .font(.system(size: 18))
                .frame(width: 38, height: 38)
                .foregroundStyle(player.repeatAll ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
        }
        .toggleStyle(.button)
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
    }
}

/// The song's More menu: copy or share its link.
private struct MoreMenu: View {
    let item: QueueItem?

    var body: some View {
        Menu {
            if let item, let url = URL(string: "https://music.youtube.com/watch?v=\(item.videoID)") {
                Button("Copy Link", systemImage: "link") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.absoluteString, forType: .string)
                }
                ShareLink(item: url)
            }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
        .labelStyle(.iconOnly)
        .menuIndicator(.hidden)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .disabled(item == nil)
    }
}

/// Up Next inside Now Playing: the songs after this one, with their lengths.
private struct UpNextList: View {
    @Environment(Player.self) private var player

    var body: some View {
        let base = (player.index ?? -1) + 1
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(player.queue.enumerated().dropFirst(base)), id: \.element.id) { i, item in
                    Button { player.start(i) } label: {
                        HStack(spacing: 10) {
                            ArtworkView(url: item.artworkURL)
                                .frame(width: 38, height: 38)
                                .clipShape(.rect(cornerRadius: 5))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title).fontWeight(.semibold)
                                Text(item.artist).font(.callout).foregroundStyle(.secondary)
                            }
                            .lineLimit(1)
                            Spacer(minLength: 4)
                            if let duration = item.duration {
                                Text(timeText(duration))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(6)
                        .contentShape(.rect)
                        .modifier(RowHighlight())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
        }
        .overlay {
            if base >= player.queue.count {
                ContentUnavailableView("Nothing next", systemImage: "list.bullet",
                                       description: Text("Songs you queue show up here."))
            }
        }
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
