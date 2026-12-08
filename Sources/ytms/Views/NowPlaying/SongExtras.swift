import Observation
import YTMKit

/// Lyrics and Related for the song playing, for Now Playing's tabs. The song's watch-next ids are
/// fetched once, each tab's page the first time it shows, and kept until another song plays.
@MainActor @Observable
final class SongExtras {
    /// The song these are for.
    private(set) var videoID: String?
    /// Nil while loading; `.success(nil)` when the song has no lyrics.
    private(set) var lyrics: Result<Lyrics?, any Error>?
    /// Nil while loading; `.success(nil)` when it has no Related tab.
    private(set) var related: Result<RelatedPage?, any Error>?
    @ObservationIgnored private var ids: (lyricsID: String?, relatedID: String?)?
    /// The source order `lyrics` was asked for: Settings › Lyrics › Source changing loads them again.
    @ObservationIgnored private var lyricsPreference: LyricsPreference?

    /// What the Lyrics tab shows for `videoID`: nil until it's loaded, or while another song's is showing.
    func lyrics(for videoID: String?) -> Result<Lyrics?, any Error>? {
        videoID == self.videoID ? lyrics : nil
    }

    func related(for videoID: String?) -> Result<RelatedPage?, any Error>? {
        videoID == self.videoID ? related : nil
    }

    /// The song's lyrics from the sources in the order `preference` gives (see `YTMClient.lyrics`).
    func loadLyrics(for song: QueueItem?, preferring preference: LyricsPreference) async {
        guard let song else { return }
        let videoID = song.videoID
        begin(videoID)
        // Kept until another source is chosen; a failure is tried again the next time the tab shows.
        if case .success = lyrics, preference == lyricsPreference { return }
        lyricsPreference = preference
        lyrics = nil
        do {
            let id = try await tabIDs(videoID).lyricsID
            let value = try await ytm.lyrics(id, title: song.title, artist: song.artist, album: song.album,
                                             duration: song.duration, preferring: preference)
            if videoID == self.videoID, preference == lyricsPreference { lyrics = .success(value) }
        } catch where !Task.isCancelled && videoID == self.videoID && preference == lyricsPreference {
            lyrics = .failure(error)
        } catch {}
    }

    func loadRelated(for videoID: String?) async {
        guard let videoID else { return }
        begin(videoID)
        if case .success = related { return }   // a failure is tried again the next time the tab shows
        related = nil
        do {
            let id = try await tabIDs(videoID).relatedID
            var value: RelatedPage? = if let id { try await ytm.related(id) } else { nil }
            if value.map({ $0.shelves.isEmpty && $0.about == nil }) ?? true,
               let similar = try? await ytm.radio(videoID: videoID).tracks.filter({ $0.videoID != videoID }),
               !similar.isEmpty {
                // YouTube Music has nothing related (a long live set, an upload): its radio is what's like it, what
                // its Autoplay plays after it.
                value = RelatedPage(shelves: [Shelf(title: String(localized: "Similar to this"),
                                                    items: similar.map(ShelfItem.track))], about: nil)
            }
            if videoID == self.videoID { related = .success(value) }
        } catch where !Task.isCancelled && videoID == self.videoID {
            related = .failure(error)
        } catch {}
    }

    /// Starts over when another song plays.
    private func begin(_ videoID: String) {
        guard videoID != self.videoID else { return }
        self.videoID = videoID
        ids = nil
        lyrics = nil
        related = nil
    }

    private func tabIDs(_ videoID: String) async throws -> (lyricsID: String?, relatedID: String?) {
        if let ids, videoID == self.videoID { return ids }
        let fetched = try await ytm.watchNext(videoID: videoID)
        if videoID == self.videoID { ids = fetched }
        return fetched
    }
}
