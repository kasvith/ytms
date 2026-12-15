import YTMKit

extension Account {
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
