import Foundation

/// A song saved to a playlist, taken out of one, or found there already: what the main window's banner shows.
struct PlaylistChange: Identifiable, Equatable {
    enum Kind { case added, removed, alreadyIn }

    let id = UUID()
    let kind: Kind
    let song: QueueItem
    let playlist: String

    /// Only a change can be taken back: a song that was there already wasn't one.
    var canUndo: Bool { kind != .alreadyIn }

    /// "Added to Night Drive", for VoiceOver.
    var announcement: String {
        switch kind {
        case .added: String(localized: "Added to \(playlist)")
        case .removed: String(localized: "Removed from \(playlist)")
        case .alreadyIn: String(localized: "Already in \(playlist)")
        }
    }
}
