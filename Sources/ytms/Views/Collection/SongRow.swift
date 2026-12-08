import YTMKit

/// A song table's row: its place and the song there. A playlist can hold a song twice, so it takes both to tell
/// rows apart; a row chosen stays chosen as more of the playlist loads below it.
struct SongRow: Identifiable {
    struct Place: Hashable {
        let index: Int
        let videoID: String
    }

    let index: Int
    let track: Track

    var id: Place { Place(index: index, videoID: track.videoID) }
}
