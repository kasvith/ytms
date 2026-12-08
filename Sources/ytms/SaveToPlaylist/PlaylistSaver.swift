import SwiftUI
import YTMKit

/// Save to Playlist, wherever it's asked from (the + beside Like, the song menu, ⇧⌘S): adds a song to one of
/// the account's playlists or takes it out, makes a new one with it, and remembers which were used last.
/// Each change shows the main window's banner and can be taken back there, or with Edit ▸ Undo (⌘Z).
@MainActor @Observable
final class PlaylistSaver {
    private enum Edit {
        case add, remove
        var inverse: Edit { self == .add ? .remove : .add }
    }

    /// The banner's: the last change, until it hides.
    private(set) var change: PlaylistChange?
    /// This account's, for Recent.
    private(set) var recents = RecentPlaylists()
    /// Per song, which playlists hold it.
    private var holdings: [String: PlaylistHoldings] = [:]
    /// Songs added (+) and taken out (−) here, per playlist, so its "10 songs" keeps up.
    private var countChanges: [String: Int] = [:]
    /// Changes made here, per playlist: its page, if open, loads again on each.
    private var revisions: [String: Int] = [:]
    /// Song-and-playlist pairs with an edit on its way: a second click waits for it.
    @ObservationIgnored private var pending: Set<String> = []
    /// The main window's: Edit ▸ Undo and the banner's Undo take changes back through it.
    @ObservationIgnored weak var undoManager: UndoManager?
    @ObservationIgnored private var scope = ""
    @ObservationIgnored private unowned let account: Account

    init(account: Account) { self.account = account }

    /// Shows `account`'s Recent: `Account.recentlyPlayedScope`.
    func scope(to account: String) {
        scope = account
        recents = RecentPlaylists(UserDefaults.standard.stringArray(forKey: recentsKey) ?? [])
    }

    /// Signed out: what this account's playlists held goes with it.
    func forget() {
        holdings = [:]
        countChanges = [:]
        change = nil
    }

    /// Goes up with each change made here to the playlist (`VL…` or bare id), so its open page can reload.
    func revision(of browseID: String) -> Int { revisions[String(browseID.trimmingPrefix("VL")), default: 0] }

    func holds(_ videoID: String, _ playlist: PlaylistCard) -> Bool {
        holdings[videoID]?.holds(playlist.playlistID) ?? false
    }

    /// The playlist's count as YouTube Music last listed it, with the changes made here since.
    func songCount(of playlist: PlaylistCard) -> Int? {
        playlist.songCount.map { max(0, $0 + countChanges[playlist.playlistID, default: 0]) }
    }

    /// Asks YouTube which playlists hold the song, as Save to Playlist opens. Without an answer there are
    /// no checkmarks, and nothing else is wrong, so a failure is only logged.
    func loadHoldings(of videoID: String) async {
        do {
            let held = try await ytm.playlists(holding: videoID)
            holdings[videoID, default: PlaylistHoldings()].youTube = held
        } catch {
            devLog("which playlists hold \(videoID): \(error.localizedDescription)")
        }
    }

    /// A row in Save to Playlist: adds the song, or takes it out if it's there.
    func toggle(_ song: QueueItem, in playlist: PlaylistCard) async {
        await edit(holds(song.videoID, playlist) ? .remove : .add, song, playlist)
    }

    func add(_ song: QueueItem, to playlist: PlaylistCard) async {
        await edit(.add, song, playlist)
    }

    /// New Playlist, with the song in it.
    func create(title: String, description: String = "", privacy: PlaylistPrivacy, with song: QueueItem) async {
        guard let playlist = await account.createPlaylist(title: title, description: description,
                                                          privacy: privacy, videoID: song.videoID) else { return }
        use(playlist)
        holdings[song.videoID, default: PlaylistHoldings()].edits[playlist.playlistID] = true
        revisions[playlist.playlistID, default: 0] += 1
        show(PlaylistChange(kind: .added, song: song, playlist: playlist.title))
        registerUndo(of: .add, song, playlist, named: String(localized: "Add to Playlist"))
    }

    /// The banner's Undo: the same as Edit ▸ Undo.
    func undo() {
        change = nil
        undoManager?.undo()
    }

    func hide(_ id: PlaylistChange.ID) {
        if change?.id == id { change = nil }
    }

    /// The checkmark changes at once; if YouTube says no, it changes back and the account's alert says why.
    /// An undo or redo (`quietly`) changes the playlist without a banner of its own.
    private func edit(_ edit: Edit, _ song: QueueItem, _ playlist: PlaylistCard, quietly: Bool = false) async {
        let key = song.videoID + playlist.browseID, id = playlist.playlistID
        guard pending.insert(key).inserted else { return }
        defer { pending.remove(key) }
        let before = holdings[song.videoID]?.edits[id]
        holdings[song.videoID, default: PlaylistHoldings()].edits[id] = edit == .add
        do {
            switch edit {
            case .add:
                if !quietly { use(playlist) }
                guard try await ytm.addToPlaylist(playlist.browseID, videoID: song.videoID) else {
                    devLog("\(song.videoID) is in \(playlist.browseID) already")
                    if !quietly { show(PlaylistChange(kind: .alreadyIn, song: song, playlist: playlist.title)) }
                    return
                }
            case .remove:
                try await ytm.removeFromPlaylist(playlist.browseID, videoID: song.videoID)
            }
        } catch {
            holdings[song.videoID]?.edits[id] = before
            account.fail("\(edit) \(song.videoID) in \(playlist.browseID)", error)
            return
        }
        devLog("\(edit) \(song.videoID) in \(playlist.browseID)")
        countChanges[id, default: 0] += edit == .add ? 1 : -1
        revisions[id, default: 0] += 1
        guard !quietly else {
            change = nil
            return
        }
        show(PlaylistChange(kind: edit == .add ? .added : .removed, song: song, playlist: playlist.title))
        let name = edit == .add ? String(localized: "Add to Playlist") : String(localized: "Remove from Playlist")
        registerUndo(of: edit, song, playlist, named: name)
    }

    /// Offers to take `edit` back; taking it back offers to make it again (Redo), under the same name.
    private func registerUndo(of edit: Edit, _ song: QueueItem, _ playlist: PlaylistCard, named name: String) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { saver in
            saver.registerUndo(of: edit.inverse, song, playlist, named: name)
            Task { await saver.edit(edit.inverse, song, playlist, quietly: true) }
        }
        undoManager.setActionName(name)
    }

    private func show(_ change: PlaylistChange) {
        self.change = change
        AccessibilityNotification.Announcement(change.announcement).post()
    }

    private func use(_ playlist: PlaylistCard) {
        recents.use(playlist.browseID)
        UserDefaults.standard.set(recents.ids, forKey: recentsKey)
    }

    private var recentsKey: String { "recentPlaylists." + scope }
}
