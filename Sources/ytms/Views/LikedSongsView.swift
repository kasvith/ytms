import SwiftUI
import YTMKit

/// Library › Liked Songs: the account's Liked Music playlist, as a collection page.
struct LikedSongsView: View {
    @Environment(Account.self) private var account
    @Environment(Player.self) private var player
    @State private var error: String?

    var body: some View {
        let tracks = account.liked ?? []
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                CollectionHeader(kicker: "Auto playlist", title: "Liked Songs",
                                 art: tracks.first?.thumbnails.url(atLeast: 400),
                                 summary: summary(tracks), tracks: tracks, source: "Liked Songs")
                    .padding(.bottom, 16)
                SongTable(tracks: tracks, source: "Liked Songs")
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .environment(\.playOrigin, .playlist(PlaylistCard(browseID: "VLLM", title: "Liked Songs",
                                                           subtitle: "Auto playlist",
                                                           thumbnails: tracks.first?.thumbnails ?? [])))
        .overlay {
            if !account.isSignedIn {
                ContentUnavailableView("Sign in to see your liked songs", systemImage: "hand.thumbsup",
                                       description: Text("Use the account button in the toolbar."))
            } else if let error, account.liked == nil {
                ContentUnavailableView("Couldn't load Liked Songs", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if account.liked == nil {
                ProgressView()
            } else if tracks.isEmpty {
                ContentUnavailableView("No liked songs yet", systemImage: "hand.thumbsup")
            }
        }
        .navigationTitle("Liked Songs")
        .task(id: account.isSignedIn) {
            error = nil
            guard account.isSignedIn else { return }
            do { try await account.loadLiked() } catch { self.error = error.localizedDescription }
        }
    }

    /// "212 songs · 13 hr, 4 min"
    private func summary(_ tracks: [Track]) -> String {
        let seconds = tracks.compactMap(\.duration).reduce(0, +)
        let length = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        return "\(tracks.count) songs · \(length)"
    }
}

/// An album or playlist's head: the cover, what it is, its name, who made it, a summary, Play,
/// Shuffle and More.
struct CollectionHeader: View {
    let kicker: String
    let title: String
    /// The album's artists, in the accent; clicking opens the first one's page.
    var by: [BrowseLink] = []
    let art: URL?
    let summary: String
    let tracks: [Track]
    let source: String
    /// An album's or playlist's row in Downloads, for More › Download; nil where it can't be downloaded.
    var download: DownloadItem?
    @Environment(Player.self) private var player
    @Environment(Downloads.self) private var downloads
    @Environment(\.page) private var page
    @Environment(\.playOrigin) private var origin

    var body: some View {
        HStack(alignment: .bottom, spacing: 24) {
            ArtworkView(url: art)
                .frame(width: 188, height: 188)
                .clipShape(.rect(cornerRadius: 10))
                .shadow(color: .black.opacity(0.3), radius: 20, y: 16)
            VStack(alignment: .leading, spacing: 4) {
                Text(kicker).font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                Text(title).font(.system(size: 32, weight: .heavy))
                if !by.isEmpty {
                    Button(by.map(\.name).joined(separator: ", "), action: openArtist)
                        .buttonStyle(.plain)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.tint)
                }
                Text(summary).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button("Play", systemImage: "play.fill", action: playAll)
                    .buttonStyle(.borderedProminent)
                    Button("Shuffle", systemImage: "shuffle", action: shuffleAll)
                    .buttonStyle(.bordered)
                    .tint(.primary)   // a plain pill, as in the design; the accent is Play's
                    Menu {
                        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                            player.playNext(tracks.map(QueueItem.init))
                        }
                        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
                            player.addToQueue(tracks.map(QueueItem.init))
                        }
                        if let download {
                            let downloaded = downloads.contains(item: download.id)
                            Button(downloaded ? "Remove Download" : "Download",
                                   systemImage: downloaded ? "trash" : "arrow.down.circle", action: toggleDownload)
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .menuIndicator(.hidden)
                    .labelStyle(.iconOnly)
                }
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .fontWeight(.semibold)
                .disabled(tracks.isEmpty)
                .padding(.top, 10)
            }
            .lineLimit(1)
        }
    }

    private func playAll() {
        let played = tracks.first.flatMap { origin?.played(starting: $0) }
        player.play(tracks.map(QueueItem.init), from: source, recording: played)
    }

    private func shuffleAll() {
        guard let start = tracks.indices.randomElement() else { return }
        player.isShuffled = true
        player.play(tracks.map(QueueItem.init), startingAt: start, from: source,
                    recording: origin?.played(starting: tracks[start]))
    }

    private func openArtist() {
        if let id = by.lazy.compactMap(\.browseID).first { page?.wrappedValue = .artist(id) }
    }

    private func toggleDownload() {
        guard let download else { return }
        if downloads.contains(item: download.id) {
            downloads.remove(download)
        } else {
            downloads.download(download, tracks: tracks)
        }
    }
}

/// Songs as a table: Title (with the cover), Artist, Album, Time, and a "…" menu on hover. An
/// album's is numbered instead: #, Title, Time.
struct SongTable: View {
    let tracks: [Track]
    let source: String
    var numbered = false

    static func columns(numbered: Bool) -> [Columns.Width] {
        numbered ? [.fixed(28), .share(1), .fixed(56)] : [.share(1.5), .share(1), .share(1), .fixed(56)]
    }

    var body: some View {
        HStack(spacing: 12) {
            Columns(widths: Self.columns(numbered: numbered)) {
                if numbered {
                    Text("#").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("Title")
                } else {
                    Text("Title")
                    Text("Artist")
                    Text("Album")
                }
                Text("Time").frame(maxWidth: .infinity, alignment: .trailing)
            }
            Color.clear.frame(width: 24)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .frame(height: 26)
        .accessibilityHidden(true)
        // By place, not by song: a playlist can hold a song twice.
        ForEach(tracks.enumerated(), id: \.offset) { n, track in
            SongTableRow(track: track, number: numbered ? n + 1 : nil, tracks: tracks, source: source)
        }
    }
}

private struct SongTableRow: View {
    let track: Track
    /// The album's track number; nil in a playlist's table.
    let number: Int?
    let tracks: [Track]
    let source: String
    @Environment(Player.self) private var player
    @Environment(\.playOrigin) private var origin
    @Environment(\.page) private var page
    @State private var hovering = false

    var body: some View {
        let isCurrent = player.current?.videoID == track.videoID
        HStack(spacing: 12) {
            Button { TrackActions.play(tracks, from: track, on: player, source: source, origin: origin) } label: {
                Columns(widths: SongTable.columns(numbered: number != nil)) {
                    if let number {
                        ZStack(alignment: .trailing) {
                            Text(number, format: .number).monospacedDigit().foregroundStyle(.secondary)
                                .opacity(isCurrent ? 0 : 1)
                            if isCurrent { EqualizerBars(isPlaying: player.isPlaying) }
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        title(isCurrent)
                    } else {
                        HStack(spacing: 10) {
                            ArtworkView(url: track.thumbnails.url(atLeast: 64))
                                .frame(width: 32, height: 32)
                                .overlay {
                                    if isCurrent {
                                        Color.black.opacity(0.5).overlay { EqualizerBars(isPlaying: player.isPlaying) }
                                    }
                                }
                                .clipShape(.rect(cornerRadius: 4))
                            title(isCurrent)
                        }
                        artistLinks.foregroundStyle(.secondary)
                        albumLink.foregroundStyle(.secondary)
                    }
                    Text(track.duration.map(timeText) ?? "")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .lineLimit(1)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Menu {
                SongMenu(track: track)
            } label: {
                Label("More", systemImage: "ellipsis")
            }
            .labelStyle(.iconOnly)
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .foregroundStyle(.secondary)
            .frame(width: 24)
            .opacity(hovering || isCurrent ? 1 : 0)
        }
        .padding(.horizontal, 10)
        .frame(height: number == nil ? 46 : 38)
        .background(isCurrent ? AnyShapeStyle(.fill.tertiary) : hovering ? AnyShapeStyle(.fill.quaternary)
                        : AnyShapeStyle(.clear),
                    in: .rect(cornerRadius: 7))
        .onHover { hovering = $0 }
        .contextMenu { SongMenu(track: track) }
    }

    /// Each artist's name, opening their page; one without a page is plain text.
    private var artistLinks: some View {
        HStack(spacing: 0) {
            ForEach(Array(track.artists.enumerated()), id: \.offset) { n, artist in
                if n > 0 { Text(", ") }
                if let id = artist.browseID {
                    Button(artist.name) { page?.wrappedValue = .artist(id) }.buttonStyle(RowLinkStyle())
                } else {
                    Text(artist.name)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The album's name, opening its page.
    @ViewBuilder private var albumLink: some View {
        if let album = track.album, let id = album.browseID {
            Button(album.name) { page?.wrappedValue = .collection(id) }
                .buttonStyle(RowLinkStyle())
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(track.album?.name ?? "")
        }
    }

    private func title(_ isCurrent: Bool) -> some View {
        Text(track.title)
            .fontWeight(.medium)
            .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
    }
}
