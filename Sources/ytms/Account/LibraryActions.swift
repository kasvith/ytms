import YTMKit

extension Account {
    func addSavedSong(_ track: Track) async {
        let owner = identity
        let mode = restrictedMode
        do {
            try await ytm.addLibrarySong(track.videoID)
            guard identity == owner, restrictedMode == mode else { return }
        } catch {
            if identity == owner { problem = error.localizedDescription }
            return
        }
        if let items = library.sections[.songs], !library.savedIDs.contains("t" + track.videoID) {
            library.replace(.songs, with: [.track(track)] + items)
        }
        await refreshLibrarySection(.songs, owner: owner, mode: mode)
    }

    func addSavedAlbum(_ browseID: String) async {
        let owner = identity
        let mode = restrictedMode
        do {
            try await ytm.addLibraryAlbum(browseID)
            guard identity == owner, restrictedMode == mode else { return }
        } catch {
            if identity == owner { problem = error.localizedDescription }
            return
        }
        await refreshLibrarySection(.albums, owner: owner, mode: mode)
    }

    func addSavedPlaylist(_ browseID: String) async {
        await setSavedPlaylist(browseID, saved: true)
    }

    func removeSavedPlaylist(_ browseID: String) async {
        await setSavedPlaylist(browseID, saved: false)
    }

    private func setSavedPlaylist(_ browseID: String, saved: Bool) async {
        let owner = identity
        let mode = restrictedMode
        do {
            if saved {
                try await ytm.addLibraryPlaylist(browseID)
            } else {
                try await ytm.removeLibraryPlaylist(browseID)
            }
            guard identity == owner, restrictedMode == mode else { return }
        } catch {
            if identity == owner { problem = error.localizedDescription }
            return
        }
        do {
            try await loadPlaylists()
        } catch {
            if identity == owner { problem = error.localizedDescription }
        }
    }

    private func refreshLibrarySection(_ section: LibrarySection, owner: Identity?, mode: Bool) async {
        do {
            let updated = try await ytm.libraryItems(section)
            guard identity == owner, restrictedMode == mode else { return }
            library.replace(section, with: updated)
        } catch {
            if identity == owner { problem = error.localizedDescription }
        }
    }

    func removeSaved(_ id: String, section: LibrarySection) async {
        let owner = identity
        let mode = restrictedMode
        do {
            switch section {
            case .songs: try await ytm.removeLibrarySong(id)
            case .albums: try await ytm.removeLibraryAlbum(id)
            default: return
            }
            guard identity == owner, restrictedMode == mode, let items = library.sections[section] else { return }
            let key = (section == .songs ? "t" : "a") + id
            library.replace(section, with: items.filter { $0.id != key })
        } catch {
            if identity == owner { problem = error.localizedDescription }
        }
    }

    /// An artist's page and the channel that receives the subscription can have different IDs.
    @discardableResult
    func setSubscription(_ value: Bool, browseID: String, channelID: String? = nil) async -> Bool {
        let owner = identity
        let mode = restrictedMode
        do {
            var channel = channelID
            if channel == nil { channel = try await ytm.artist(browseID).channelID }
            guard let channel else { throw YTMError.badResponse("No subscription channel for this artist") }
            guard identity == owner, restrictedMode == mode else { return false }
            try await ytm.subscribe(channel, value)
            guard identity == owner, restrictedMode == mode else { return false }
        } catch {
            if identity == owner { problem = error.localizedDescription }
            return false
        }
        // A failed refresh after a successful edit mustn't undo the button.
        do {
            let updated = try await ytm.libraryItems(.subscriptions)
            guard identity == owner, restrictedMode == mode else { return false }
            library.replace(.subscriptions, with: updated)
        } catch {
            if identity == owner { problem = error.localizedDescription }
        }
        return true
    }
}
