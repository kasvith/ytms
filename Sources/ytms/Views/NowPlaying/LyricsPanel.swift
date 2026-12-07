import SwiftUI
import YTMKit

/// Now Playing's Lyrics tab: the song's lyrics large on the dark wash, as in the design, with their
/// source small under them. Timed lyrics follow the song; plain ones just scroll. Settings › Lyrics
/// picks the source and the size.
struct LyricsPanel: View {
    let extras: SongExtras
    /// The mini player's: lines 2/3 the size, closer to the edges, one quiet line when there are none.
    var compact = false
    @Environment(Player.self) private var player
    @AppStorage("lyricsSource") private var source = LyricsPreference.automatic
    @AppStorage("lyricsTextSize") private var textSize = LyricsTextSize.medium

    var body: some View {
        let videoID = player.current?.videoID
        let scale: CGFloat = compact ? 16.0 / 24 : 1
        let inset: CGFloat = compact ? 8 : 24
        Group {
            switch extras.lyrics(for: videoID) {
            case .success(let lyrics?)? where lyrics.isSynced:
                // The position is read here, so the lines redraw when the current one changes,
                // not on each of Player's 0.1 s ticks.
                SyncedLyrics(lyrics: lyrics, current: lyrics.line(at: player.position), textSize: textSize,
                             scale: scale, inset: inset)
            case .success(let lyrics?)?:
                PlainLyrics(lyrics: lyrics, textSize: textSize, scale: scale, inset: inset)
            case .failure(let error)?:
                unavailable("Couldn't load the lyrics", systemImage: "wifi.exclamationmark",
                            description: Text(error.localizedDescription))
            case nil where videoID != nil:
                ProgressView()
            default:
                unavailable("No lyrics for this song", systemImage: "quote.bubble",
                            description: Text(source == .youTubeMusic
                                              ? "YouTube Music doesn't have them yet."
                                              : "Neither YouTube Music nor LRCLib has them yet."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: [videoID, source.rawValue]) { await load() }
    }

    /// Why there are no lyrics: large in Now Playing, its title alone in the mini player.
    @ViewBuilder
    private func unavailable(_ title: LocalizedStringKey, systemImage: String, description: Text) -> some View {
        if compact {
            Text(title).font(.callout).foregroundStyle(.secondary)
        } else {
            ContentUnavailableView(title, systemImage: systemImage, description: description)
        }
    }

    private func load() async {
        await extras.loadLyrics(for: player.current, preferring: source)
    }
}
