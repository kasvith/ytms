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

/// An album or playlist's head: the cover, what it is, its name, a summary, Play, Shuffle and More.
struct CollectionHeader: View {
    let kicker: String
    let title: String
    let art: URL?
    let summary: String
    let tracks: [Track]
    let source: String
    @Environment(Player.self) private var player

    var body: some View {
        HStack(alignment: .bottom, spacing: 24) {
            ArtworkView(url: art)
                .frame(width: 188, height: 188)
                .clipShape(.rect(cornerRadius: 10))
                .shadow(color: .black.opacity(0.3), radius: 20, y: 16)
            VStack(alignment: .leading, spacing: 4) {
                Text(kicker).font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                Text(title).font(.system(size: 32, weight: .heavy))
                Text(summary).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button("Play", systemImage: "play.fill") {
                        player.play(tracks.map(QueueItem.init), from: source)
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Shuffle", systemImage: "shuffle") {
                        player.isShuffled = true
                        player.play(tracks.map(QueueItem.init), startingAt: tracks.indices.randomElement() ?? 0,
                                    from: source)
                    }
                    .buttonStyle(.bordered)
                    .tint(.primary)   // a plain pill, as in the design; the accent is Play's
                    Menu {
                        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                            player.playNext(tracks.map(QueueItem.init))
                        }
                        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
                            player.addToQueue(tracks.map(QueueItem.init))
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
}

/// Songs as a table: Title (with the cover), Artist, Album, Time, and a "…" menu on hover.
struct SongTable: View {
    let tracks: [Track]
    let source: String

    static let columns: [Columns.Width] = [.share(1.5), .share(1), .share(1), .fixed(56)]

    var body: some View {
        HStack(spacing: 12) {
            Columns(widths: Self.columns) {
                Text("Title")
                Text("Artist")
                Text("Album")
                Text("Time").frame(maxWidth: .infinity, alignment: .trailing)
            }
            Color.clear.frame(width: 24)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .frame(height: 26)
        .accessibilityHidden(true)
        ForEach(tracks) { track in
            SongTableRow(track: track, tracks: tracks, source: source)
        }
    }
}

private struct SongTableRow: View {
    let track: Track
    let tracks: [Track]
    let source: String
    @Environment(Player.self) private var player
    @State private var hovering = false

    var body: some View {
        let isCurrent = player.current?.videoID == track.videoID
        HStack(spacing: 12) {
            Button { TrackActions.play(tracks, from: track, on: player, source: source) } label: {
                Columns(widths: SongTable.columns) {
                    HStack(spacing: 10) {
                        ArtworkView(url: track.thumbnails.url(atLeast: 64))
                            .frame(width: 32, height: 32)
                            .clipShape(.rect(cornerRadius: 4))
                        Text(track.title)
                            .fontWeight(.medium)
                            .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    }
                    Text(track.artists.map(\.name).joined(separator: ", ")).foregroundStyle(.secondary)
                    Text(track.album?.name ?? "").foregroundStyle(.secondary)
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
        .frame(height: 46)
        .background(isCurrent ? AnyShapeStyle(.fill.tertiary) : hovering ? AnyShapeStyle(.fill.quaternary)
                        : AnyShapeStyle(.clear),
                    in: .rect(cornerRadius: 7))
        .onHover { hovering = $0 }
        .contextMenu { SongMenu(track: track) }
    }
}
