/// Which of the account's playlists hold one song, by bare id: YouTube's answer, which lags a few seconds
/// behind an edit, with this session's own adds and removes on top of it.
struct PlaylistHoldings: Equatable {
    /// What `playlists(holding:)` said; nil until it answers.
    var youTube: Set<String>?
    /// Added (true) or taken out (false) here since, whatever YouTube says.
    var edits: [String: Bool] = [:]

    func holds(_ playlistID: String) -> Bool {
        edits[playlistID] ?? youTube?.contains(playlistID) ?? false
    }
}
