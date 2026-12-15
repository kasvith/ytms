import SwiftUI
import YTMKit

/// A playlist page's songs, in order. On the account's own playlist they're shaped here: moved and taken out,
/// each change shown at once and sent to YouTube Music, and taken back with Edit ▸ Undo (⌘Z) or, for a removal,
/// the banner's Undo. A change YouTube Music refuses goes back, and the page loads again.
@MainActor @Observable
final class PlaylistSongs {
    var tracks: [Track] = []
    /// The page's name for it; the sidebar's, renamed there or here, goes first.
    private var pageTitle = ""
    /// Its description, as changed here before YouTube Music has it.
    private(set) var about = ""
    /// Who sees it.
    private(set) var privacy: PlaylistPrivacy?
    /// YouTube Music's orders for the playlist, from its Sort menu.
    private(set) var sorts: [PlaylistSort] = []
    private var chosenSort: PlaylistSort?
    private(set) var isSorting = false
    private var sortReload: Int?
    private(set) var sortsByLikes = false
    private(set) var loadingLikes = false
    private(set) var likesUnavailable = false
    private var likeCounts: [String: Int] = [:]

    var displayedTracks: [Track] {
        guard sortsByLikes else { return tracks }
        return tracks.sorted { (likeCounts[$0.videoID] ?? -1) > (likeCounts[$1.videoID] ?? -1) }
    }

    var likeLookupIDs: [String] {
        sortsByLikes && canShape ? tracks.map(\.videoID).uniqued(by: \.self) : []
    }

    /// The account's own playlist, every song with its entry id: its songs can be shaped. Nil on any other page.
    private(set) var playlist: PlaylistCard?
    /// The account's own playlist, even while its songs load: songs can be added to it.
    private(set) var card: PlaylistCard?
    /// Goes up when a change is refused: the page loads again, to show what YouTube Music has.
    private(set) var reloads = 0
    @ObservationIgnored private weak var account: Account?

    var canShape: Bool { playlist != nil }

    /// The playlist on YouTube Music, to copy or share.
    var link: URL? { playlist?.link }

    var title: String {
        account?.playlists.first { $0.browseID == playlist?.browseID }?.title ?? pageTitle
    }

    /// Rows move only in Manual ordering: in any other, YouTube Music puts them in its order.
    var canMove: Bool { canShape && !isSorting && !sortsByLikes && chosenSort?.isManual != false }

    /// How the playlist is ordered. Set, it's saved on YouTube Music, as its Sort menu does, and the songs load
    /// again in that order.
    var sort: PlaylistSort? {
        get { chosenSort }
        set {
            guard !isSorting, let playlist else { return }
            sortsByLikes = false
            guard let newValue, newValue != chosenSort else { return }
            isSorting = true
            Task {
                do {
                    try await ytm.sortPlaylist(newValue)
                    sortReload = reloads + 1
                    devLog("sorted \(playlist.browseID): \(newValue.title)")
                } catch {
                    isSorting = false
                    account?.fail("sort \(playlist.browseID)", error)
                }
                reloads += 1
            }
        }
    }

    /// A sort is ready only after the refreshed rows have landed.
    func finishedLoading(revision: Int) {
        guard let sortReload, revision >= sortReload else { return }
        self.sortReload = nil
        isSorting = false
    }

    /// The page as loaded so far. The account's own playlist can be shaped once all of it is here (`complete`):
    /// Move to Bottom goes past songs not loaded yet.
    func show(_ tracks: [Track], of page: CollectionPage, browseID: String, account: Account, complete: Bool) {
        self.tracks = tracks
        sorts = page.sorts
        chosenSort = page.sorts.first(where: \.isSelected)
        pageTitle = page.title
        about = page.description ?? ""
        privacy = page.privacy
        self.account = account
        card = page.isEditable ? PlaylistCard(browseID: browseID, title: page.title, subtitle: "",
                                              thumbnails: page.thumbnails, isEditable: true) : nil
        playlist = complete && tracks.allSatisfy { $0.setVideoID != nil } ? card : nil
    }

    /// Edit Details' Save: whatever changed goes to YouTube Music, the name through the account, so the sidebar
    /// keeps up.
    func save(title: String, about: String, privacy: PlaylistPrivacy?) {
        rename(to: title)
        let newAbout = about != self.about ? about : nil, newPrivacy = privacy != self.privacy ? privacy : nil
        guard newAbout != nil || newPrivacy != nil else { return }
        if let newAbout { self.about = newAbout }
        if let newPrivacy { self.privacy = newPrivacy }
        edit(description: newAbout, privacy: newPrivacy)
    }

    private func rename(to title: String) {
        guard let playlist, let account, title != self.title else { return }
        let before = pageTitle
        pageTitle = title
        Task {
            if await !account.renamePlaylist(playlist.browseID, to: title) { pageTitle = before }
        }
    }

    /// Sends the change; then the page loads again, its header as YouTube Music has it.
    private func edit(description: String? = nil, privacy: PlaylistPrivacy? = nil) {
        guard let playlist else { return }
        Task {
            do {
                try await ytm.editPlaylist(playlist.browseID, description: description, privacy: privacy)
                devLog("edited \(playlist.browseID)")
            } catch {
                account?.fail("edit \(playlist.browseID)", error)
            }
            reloads += 1
        }
    }

    // MARK: Moving

    /// Moves the songs (rows of this playlist, in any order) to just before `successor`, or to the end, in the
    /// playlist's order.
    func move(_ songs: [Track], before successor: Track?, named name: String = String(localized: "Move")) {
        guard canMove else { return }
        let moving = Set(songs.compactMap(\.setVideoID))
        guard successor.flatMap(\.setVideoID).map(moving.contains) != true else { return }
        var order = tracks.filter { !moving.contains($0.setVideoID ?? "") }
        let at = successor.flatMap { s in order.firstIndex { $0.setVideoID == s.setVideoID } } ?? order.endIndex
        order.insert(contentsOf: tracks.filter { moving.contains($0.setVideoID ?? "") }, at: at)
        reorder(to: order, named: name)
    }

    /// One place up: just before the song above the first of them.
    func moveUp(_ songs: [Track]) {
        guard let first = firstIndex(of: songs), first > 0 else { return }
        move(songs, before: tracks[first - 1], named: String(localized: "Move Up"))
    }

    /// One place down: just after the song below the last of them.
    func moveDown(_ songs: [Track]) {
        guard let last = lastIndex(of: songs), last + 1 < tracks.count else { return }
        move(songs, before: last + 2 < tracks.count ? tracks[last + 2] : nil, named: String(localized: "Move Down"))
    }

    func moveToTop(_ songs: [Track]) {
        let moving = Set(songs.compactMap(\.setVideoID))
        move(songs, before: tracks.first { !moving.contains($0.setVideoID ?? "") },
             named: String(localized: "Move to Top"))
    }

    func moveToBottom(_ songs: [Track]) { move(songs, before: nil, named: String(localized: "Move to Bottom")) }

    func canMoveUp(_ songs: [Track]) -> Bool { canMove && (firstIndex(of: songs) ?? 0) > 0 }

    func canMoveDown(_ songs: [Track]) -> Bool {
        canMove && (lastIndex(of: songs).map { $0 + 1 < tracks.count } ?? false)
    }

    /// Shows `order` (the same songs) and sends the moves that make it; Undo goes back the same way.
    private func reorder(to order: [Track], named name: String) {
        guard canMove, let playlist, order != tracks else { return }
        let before = tracks
        tracks = order
        account?.saver.undoManager?.registerUndo(withTarget: self) { $0.reorder(to: before, named: name) }
        account?.saver.undoManager?.setActionName(name)
        let moves = YTMClient.moves(from: before.compactMap(\.setVideoID), to: order.compactMap(\.setVideoID))
        Task {
            do {
                try await ytm.movePlaylistEntries(playlist.browseID, moves)
                devLog("moved \(moves.count) in \(playlist.browseID)")
            } catch {
                refused("move in \(playlist.browseID)", error)
            }
        }
    }

    // MARK: Taking out

    /// Takes the songs out, those entries alone; the banner offers Undo, which puts them back where they were.
    func remove(_ songs: [Track]) {
        guard let playlist else { return }
        let going = Set(songs.compactMap(\.setVideoID))
        let gone = tracks.filter { going.contains($0.setVideoID ?? "") }
        guard !gone.isEmpty else { return }
        let before = tracks
        tracks.removeAll { going.contains($0.setVideoID ?? "") }
        account?.saver.took(gone.map(QueueItem.init), outOf: playlist)
        account?.saver.undoManager?.registerUndo(withTarget: self) { $0.putBack(gone, into: before) }
        account?.saver.undoManager?.setActionName(String(localized: "Remove from Playlist"))
        Task {
            do {
                try await ytm.removePlaylistEntries(playlist.browseID, gone)
                devLog("removed \(gone.count) from \(playlist.browseID)")
            } catch {
                refused("remove from \(playlist.browseID)", error)
            }
        }
    }

    /// Songs put in from the page (dragged, or a suggestion's +): they show at once, just before `next` (nil: at
    /// the end), and YouTube Music catches up behind: in at its end, then moved there. Songs it already has stay
    /// out, as YouTube Music skips them. ⌘Z takes them out again.
    func add(_ songs: [Track], before next: Track?) {
        guard let playlist else { return }
        let coming = songs.uniqued(by: \.videoID).filter { song in !tracks.contains { $0.videoID == song.videoID } }
            .map { song in
                var song = song
                song.setVideoID = nil   // until YouTube Music names the entry
                return song
            }
        guard !coming.isEmpty else { return }
        let wasManual = canMove
        let at = next.flatMap { next in tracks.firstIndex { $0.setVideoID == next.setVideoID } } ?? tracks.count
        tracks.insert(contentsOf: coming, at: at)
        account?.saver.put(coming.map(QueueItem.init), backInto: playlist)
        Task {
            do {
                let entries = try await ytm.addPlaylistEntries(playlist.browseID, videoIDs: coming.map(\.videoID))
                guard entries.count == coming.count else { return reloads += 1 }
                for (song, entry) in zip(coming, entries) {
                    if let row = tracks.firstIndex(where: { $0.setVideoID == nil && $0.videoID == song.videoID }) {
                        tracks[row].setVideoID = entry
                    }
                }
                // YouTube Music has them at its end; here they're wherever they were let go (or moved since).
                let order = tracks.compactMap(\.setVideoID)
                let moves = YTMClient.moves(from: order.filter { !entries.contains($0) } + entries, to: order)
                if wasManual, canMove, !moves.isEmpty { try await ytm.movePlaylistEntries(playlist.browseID, moves) }
                devLog("put \(entries.count) songs into \(playlist.browseID), \(moves.count) moves")
                if !wasManual || !canMove { reloads += 1 }
                account?.saver.undoManager?.registerUndo(withTarget: self) { own in
                    own.remove(own.tracks.filter { entries.contains($0.setVideoID ?? "") })
                }
            } catch {
                refused("put songs into \(playlist.browseID)", error)
            }
        }
    }

    /// Undo of a removal: the songs go back in, at the end, then where they were in `order`. If YouTube Music
    /// doesn't say what their new entries are, they stay at the end and the page loads again to show them.
    private func putBack(_ songs: [Track], into order: [Track]) {
        guard let playlist else { return }
        account?.saver.put(songs.map(QueueItem.init), backInto: playlist)
        let wasManual = canMove
        account?.saver.undoManager?.registerUndo(withTarget: self) { $0.remove(songs) }
        Task {
            do {
                let entries = try await ytm.addPlaylistEntries(playlist.browseID, videoIDs: songs.map(\.videoID))
                guard entries.count == songs.count else { return reloads += 1 }
                guard wasManual, canMove else { return reloads += 1 }
                let renamed = Dictionary(uniqueKeysWithValues: zip(songs.compactMap(\.setVideoID), entries))
                let restored = order.map { song in
                    var song = song
                    song.setVideoID = song.setVideoID.map { renamed[$0] ?? $0 }
                    return song
                }
                let added = tracks + songs.enumerated().map { n, song in
                    var song = song
                    song.setVideoID = entries[n]
                    return song
                }
                let moves = YTMClient.moves(from: added.compactMap(\.setVideoID), to: restored.compactMap(\.setVideoID))
                tracks = restored
                try await ytm.movePlaylistEntries(playlist.browseID, moves)
            } catch {
                refused("put back in \(playlist.browseID)", error)
            }
        }
    }

    // MARK: -

    private func refused(_ what: String, _ error: any Error) {
        account?.fail(what, error)
        reloads += 1
    }

    private func firstIndex(of songs: [Track]) -> Int? {
        let ids = Set(songs.compactMap(\.setVideoID))
        return tracks.firstIndex { ids.contains($0.setVideoID ?? "") }
    }

    private func lastIndex(of songs: [Track]) -> Int? {
        let ids = Set(songs.compactMap(\.setVideoID))
        return tracks.lastIndex { ids.contains($0.setVideoID ?? "") }
    }
}

extension PlaylistSongs {
    enum SortChoice: Hashable {
        case server(PlaylistSort?)
        case mostLiked
    }

    var sortChoice: SortChoice {
        get { sortsByLikes ? .mostLiked : .server(sort) }
        set {
            switch newValue {
            case .server(let value): sort = value
            case .mostLiked: sortsByLikes = true
            }
        }
    }

    private static let anonymousLikesClient = YTMClient()

    func loadLikes() async {
        let ids = likeLookupIDs
        loadingLikes = !ids.isEmpty
        likesUnavailable = false
        let anonymous = Self.anonymousLikesClient
        var counts = likeCounts
        let missing = ids.filter { counts[$0] == nil }
        // Bound concurrent requests even for a very long playlist.
        for start in stride(from: 0, to: missing.count, by: 4) {
            guard !Task.isCancelled else { return }
            let batch = missing[start..<min(start + 4, missing.count)]
            await withTaskGroup(of: (String, Int?).self) { group in
                for id in batch {
                    group.addTask { (id, try? await anonymous.videoLikeCount(id)) }
                }
                for await (id, count) in group { counts[id] = count }
            }
            guard !Task.isCancelled else { return }
            likeCounts = counts
        }
        guard !Task.isCancelled else { return }
        likesUnavailable = ids.contains { counts[$0] == nil }
        loadingLikes = false
    }
}
