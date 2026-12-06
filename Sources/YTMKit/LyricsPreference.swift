/// Settings › Lyrics › Source: which source is asked first. Synced lyrics from either source beat
/// plain ones from the first.
public enum LyricsPreference: String, Sendable, CaseIterable {
    /// YouTube Music's timed, LRCLib's synced, YouTube Music's plain, then LRCLib's.
    case automatic
    /// LRCLib's synced, YouTube Music's timed, LRCLib's plain, then YouTube Music's.
    case lrclib
    /// YouTube Music's alone: timed, else plain.
    case youTubeMusic
}
