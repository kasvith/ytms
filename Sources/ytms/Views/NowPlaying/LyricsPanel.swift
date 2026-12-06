import SwiftUI
import YTMKit

/// Now Playing's Lyrics tab: the song's lyrics large on the dark wash, as in the design, with their
/// source small under them. Timed lyrics follow the song; plain ones just scroll. Settings › Lyrics
/// picks the source and the size.
struct LyricsPanel: View {
    let extras: SongExtras
    @Environment(Player.self) private var player
    @AppStorage("lyricsSource") private var source = LyricsPreference.automatic
    @AppStorage("lyricsTextSize") private var textSize = LyricsTextSize.medium

    var body: some View {
        let videoID = player.current?.videoID
        Group {
            switch extras.lyrics(for: videoID) {
            case .success(let lyrics?)? where lyrics.isSynced:
                // The position is read here, so the lines redraw when the current one changes,
                // not on each of Player's 0.1 s ticks.
                SyncedLyrics(lyrics: lyrics, current: lyrics.line(at: player.position), textSize: textSize)
            case .success(let lyrics?)?:
                PlainLyrics(lyrics: lyrics, textSize: textSize)
            case .failure(let error)?:
                ContentUnavailableView("Couldn't load the lyrics", systemImage: "wifi.exclamationmark",
                                       description: Text(error.localizedDescription))
            case nil where videoID != nil:
                ProgressView()
            default:
                ContentUnavailableView("No lyrics for this song", systemImage: "quote.bubble",
                                       description: Text(source == .youTubeMusic
                                                         ? "YouTube Music doesn't have them yet."
                                                         : "Neither YouTube Music nor LRCLib has them yet."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: [videoID, source.rawValue]) { await load() }
    }

    private func load() async {
        await extras.loadLyrics(for: player.current, preferring: source)
    }
}
