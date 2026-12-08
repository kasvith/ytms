import SwiftUI
import WidgetShared
import YTMKit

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

    /// YouTube's picture URLs carry their size (`=w120-h120…` for artwork, `=s88…` for account and
    /// channel pictures); ask for a bigger one.
    func artwork(size: Int) -> URL {
        // Video thumbnails come as hqdefault, 480×360 with the picture letterboxed; maxresdefault is 1280×720.
        if host == "i.ytimg.com", size > 480, pathComponents.count == 4, pathComponents[1] == "vi" {
            return URL(string: "https://i.ytimg.com/vi/\(pathComponents[2])/maxresdefault.jpg") ?? self
        }
        let string = absoluteString
        if let range = string.range(of: #"=w\d+-h\d+"#, options: .regularExpression) {
            return URL(string: string.replacingCharacters(in: range, with: "=w\(size)-h\(size)")) ?? self
        }
        if let range = string.range(of: #"=s\d+"#, options: .regularExpression) {
            return URL(string: string.replacingCharacters(in: range, with: "=s\(size)")) ?? self
        }
        return self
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
    /// Where the cover flies to and from the bar's.
    let cover: Namespace.ID
    @Environment(Player.self) private var player
    @AppStorage("nowPlayingTab") private var tab = NowPlayingTab.upNext
    @Environment(\.isFullScreen) private var isFullScreen
    @Environment(FullScreenReveal.self) private var reveal: FullScreenReveal?
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @State private var extras = SongExtras()
    /// Taken on opening: left on the page under it, keyboard focus fell to the toolbar's Shuffle,
    /// whose ring then showed through Now Playing.
    @FocusState private var hasFocus: Bool

    var body: some View {
        let art = player.current.flatMap { $0.isVideo ? $0.videoArtwork : $0.artworkURL?.artwork(size: 1200) }
        VStack(spacing: 0) {
            header
            HStack(spacing: 48) {
                PlayerColumn(art: art, cover: cover)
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
        .focusable()
        .focusEffectDisabled()
        .focused($hasFocus)
        .onAppear { hasFocus = true }
        .modifier(IdleFade(isOn: isFullScreen))
    }

    /// In the title bar: the panel's tabs, AirPlay, Mini Player. Close is the window toolbar's one
    /// button, just after the window's own (RootView): the toolbar takes clicks there. In full screen,
    /// where the toolbar only comes down with the menu bar, Close is here too, stepping back while the
    /// menu bar brings the toolbar's down beside the window's buttons.
    private var header: some View {
        HStack(spacing: 10) {
            if isFullScreen {
                Button("Close Now Playing", systemImage: "chevron.down") { showsNowPlaying?.wrappedValue = false }
                    .keyboardShortcut(.cancelAction)
                    .opacity(reveal?.isShown == true ? 0 : 1)
                    .allowsHitTesting(reveal?.isShown != true)
                    .accessibilityHidden(reveal?.isShown == true)
                    .animation(.easeOut(duration: 0.12), value: reveal?.isShown)
            }
            Spacer()
            AirPlayButton(size: 36, onGlass: true)
            MiniPlayerButton()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))   // plain glass: .glass takes the accent
        .overlay {
            Picker("Show", selection: $tab) {
                ForEach(NowPlayingTab.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.large)
            .fixedSize()
            .tint(.white.opacity(0.22))   // the chosen tab a soft chip, not the accent
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background { Color.clear.titleBarArea() }   // the window moves only by our drag (TitleBarArea)
        .followsMenuBar(reveal)
        .fadesWhenIdle()
    }

    @ViewBuilder private var panel: some View {
        switch tab {
        case .upNext:
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    if let source = player.source {
                        Text("Playing from \(source)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    UpNextMenu(onGlass: true)
                }
                .padding(.leading, 20)
                .padding(.trailing, 14)
                .padding(.top, 10)
                UpNextList()
                AutoplayToggle().padding(.horizontal, 14).padding(.bottom, 14)
            }
        case .lyrics:
            LyricsPanel(extras: extras)
        case .related:
            RelatedPanel(extras: extras)
        }
    }
}

/// The cover (16:9 for a video), then title and artist with Like and More, the seek bar, the
/// transport and the volume, all as wide as the cover.
private struct PlayerColumn: View {
    let art: URL?
    let cover: Namespace.ID
    @Environment(Player.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        let isVideo = player.current?.isVideo ?? false
        let width: CGFloat = isVideo ? 600 : 380
        VStack(spacing: 16) {
            Color.clear   // bounds the filled picture, whatever size it flies through
                .overlay { ArtworkView(url: art, fallback: player.current?.artworkURL) }
                .clipShape(.rect(cornerRadius: 12))
                // Before the frame, so the cover takes the size it's flying through.
                .matchedGeometryEffect(id: "cover", in: cover, properties: reduceMotion ? [] : .frame)
                .frame(width: width, height: isVideo ? 338 : 380)
                .songDrag { player.current.map { [Track($0)] } ?? [] }
                .shadow(color: .black.opacity(0.5), radius: 30, y: 24)
                .scaleEffect(player.isPlaying ? 1 : 0.94)
                .animation(.spring(duration: 0.5, bounce: 0.3), value: player.isPlaying)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing playing")
                        .font(.system(size: 22, weight: .bold))
                    // Their page, as in the design: Now Playing steps aside for it.
                    Button(player.current?.artist ?? "", action: goToArtist)
                        .buttonStyle(RowLinkStyle())
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .accessibilityHint("Shows the artist")
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                SaveToPlaylistButton(song: player.current, answersShortcut: true)
                    .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
                LikeButton(videoID: player.current?.videoID)
                    .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
                MoreMenu(item: player.current)
            }
            .padding(.top, 6)
            .frame(width: width)
            VStack(spacing: 3) {
                SeekBar(thickness: 6, height: 14)
                HStack {
                    if player.isLive {
                        LiveTag(large: true)
                    } else {
                        Text(timeText(player.position))
                    }
                    Spacer()
                    if !player.isLive {
                        Text("−\(timeText(max(0, player.duration - player.position)))")
                    }
                }
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .frame(width: width)
            .fadesWhenIdle()
            Transport()
                .fadesWhenIdle()
            VolumeSlider()
                .tint(.white)
                .frame(width: isVideo ? 300 : 240)
                .fadesWhenIdle()
        }
    }

    private func goToArtist() {
        guard let id = player.current?.artistID else { return }
        showsNowPlaying?.wrappedValue = false
        page?.wrappedValue = .artist(id)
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
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        Menu {
            if let item, let url = URL(string: "https://music.youtube.com/watch?v=\(item.videoID)") {
                Button("Start Radio", systemImage: "dot.radiowaves.left.and.right", action: startRadio)
                Divider()
                if let artistID = item.artistID {
                    Button("Go to Artist", systemImage: "music.microphone") { open(.artist(artistID)) }
                }
                if let albumID = item.albumID {
                    Button("Go to Album", systemImage: "square.stack") { open(.collection(albumID)) }
                }
                Divider()
                Button("Copy Link", systemImage: "link") { copy(url) }
                ShareLink(item: url)
            }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
        .disabled(item == nil)
    }

    private func startRadio() {
        guard let item else { return }
        Task { await player.playRadio(from: item) }
    }

    /// A page, with Now Playing stepping aside for it.
    private func open(_ target: SidebarItem) {
        showsNowPlaying?.wrappedValue = false
        page?.wrappedValue = target
    }

    private func copy(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }
}

/// Up Next inside Now Playing: the songs after this one, with their lengths.
private struct UpNextList: View {
    @Environment(Player.self) private var player

    var body: some View {
        let base = (player.index ?? -1) + 1
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(player.queue.enumerated().dropFirst(base), id: \.element.id) { i, item in
                    Button { player.start(i) } label: {
                        HStack(spacing: 10) {
                            ArtworkView(url: item.artworkURL)
                                .frame(width: 38, height: 38)
                                .clipShape(.rect(cornerRadius: 5))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title).fontWeight(.semibold)
                                Text(item.isAutoplay ? "\(item.artist) · Autoplay" : item.artist)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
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
                        .opacity(item.isAutoplay ? 0.6 : 1)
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
    /// Settings › Appearance › Living artwork; off, like Reduce Motion, the blur stands still.
    @AppStorage("livingArtwork") private var living = true

    var body: some View {
        let still = reduceMotion || !living
        GeometryReader { geo in
            // Blurred small, flattened, then scaled up to cover the window: it looks the same as
            // blurring a window-sized picture every frame, for a sliver of the work.
            let base: CGFloat = 120
            let fill = max(geo.size.width, geo.size.height) / base * 1.6
            TimelineView(.animation(paused: still)) { context in
                let t = still ? 0 : context.date.timeIntervalSinceReferenceDate
                ArtworkView(url: url)
                    .frame(width: base, height: base)
                    .blur(radius: 70 / fill)
                    .saturation(1.4)
                    .drawingGroup()
                    .scaleEffect(fill * (1 + 0.05 * sin(t / 9)))
                    .rotationEffect(.degrees(6 * sin(t / 13)))
                    .offset(x: 40 * sin(t / 11), y: 30 * cos(t / 15))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .overlay { Color.black.opacity(0.32) }
        // The design's ground, under a cover still loading or a song without one: never the page.
        .background(Color(red: 20 / 255, green: 20 / 255, blue: 22 / 255))
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
