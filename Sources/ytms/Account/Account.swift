import CryptoKit
import SwiftUI
import YTMKit

/// The signed-in YouTube account, if any. The session's cookies live in the Keychain, and every
/// change (Set-Cookie, rotation) is written back, so the saved copy never goes stale.
@MainActor @Observable
final class Account {
    private(set) var info: AccountInfo?
    private(set) var isSignedIn = false
    var problem: String?
    /// Liked Music, newest first; nil until it has loaded.
    private(set) var liked: [Track]?
    /// Which songs are liked, for every like button; changes at once, before YouTube answers.
    private(set) var likedIDs: Set<String> = []
    /// The sidebar's playlists, as YouTube Music lists them; Liked Music aside (that's Liked Songs).
    private(set) var playlists: [PlaylistCard] = []
    /// Signing in, the library still on its way: the sidebar shimmers where the playlists go.
    private(set) var isLoadingLibrary = false
    /// Restricted Mode as requests carry it (Settings › Account): Home reloads on it, as on signing in.
    private(set) var restrictedMode = UserDefaults.standard.bool(forKey: "restrictedMode")

    /// For `.alert(isPresented:)`: dismissing the alert clears the problem.
    var showsProblem: Bool {
        get { problem != nil }
        set { if !newValue { problem = nil } }
    }

    nonisolated private static let key = "youtube-cookies"
    /// Keychain writes, in order and off the main thread and the request path: a write can wait on
    /// macOS asking whether ytms may use its own item, and nothing else should wait with it.
    nonisolated private static let saving = DispatchQueue(label: "ytms.keychain", qos: .utility)

    nonisolated private static func save(_ cookies: String?) {
        saving.async { Keychain.set(cookies, for: key) }
    }
    @ObservationIgnored private var session: YouTubeSession?

    @ObservationIgnored private var restored = false
    /// The saved session has been tried; until then, signed out may only mean "not yet".
    private(set) var hasRestored = false
    /// The search field's Recent, this account's.
    let searches = RecentSearches()
    /// Save to Playlist: its Recent, which playlists hold a song, the banner after a change.
    @ObservationIgnored private(set) lazy var saver = PlaylistSaver(account: self)

    /// Signs back in with the saved session. Off the main thread: a Keychain read can wait on
    /// macOS's "allow access" dialog (every rebuild while ad-hoc signed), and the UI mustn't.
    func restore() async {
        guard !restored else { return }
        restored = true
        if let saved = await Self.savedCookies() { await signIn(cookies: saved) }
        hasRestored = true
    }

    /// This build's own session only: the dev build signs in on its own. A copy of the released app's session
    /// ended within hours, most likely as the two apps each refreshed one Google session's cookies.
    @concurrent nonisolated private static func savedCookies() async -> String? { Keychain.string(for: key) }

    func signIn(cookies: String) async {
        problem = nil
        Self.save(cookies)
        let session = YouTubeSession(cookies: cookies) { Account.save($0) }
        self.session = session
        await ytm.setAuth(session)
        await session.startRotating()
        isSignedIn = true
        isLoadingLibrary = true
        defer { isLoadingLibrary = false }
        do {
            info = try await ytm.account()
            async let loadingPlaylists: Void = retrying("load playlists") { try await self.loadPlaylists() }
            await retrying("load Liked Songs") { try await self.loadLiked() }   // like buttons show unliked until then
            await loadingPlaylists
        } catch YTMError.signedOut {
            await signOut()
            problem = "Your YouTube session ended. Sign in again."
        } catch {
            problem = error.localizedDescription
        }
    }

    /// A library read at sign-in, tried again after `pause` and twice that: YouTube Music now and then answers one
    /// with a 500, and nothing reads the playlists again this launch. Then the alert says why the sidebar is empty.
    func retrying(_ what: String, pause: Duration = .seconds(2), _ read: () async throws -> Void) async {
        for attempt in 1...3 {
            do {
                return try await read()
            } catch {
                if Task.isCancelled { return }
                if attempt == 3 { return fail(what, error) }
                devLog("\(what) failed, trying again: \(error.localizedDescription)")
                try? await Task.sleep(for: pause * attempt)
            }
        }
    }

    /// Restricted Mode on or off for every request from now on; Home reloads once the client has it.
    func setRestrictedMode(_ on: Bool) async {
        await ytm.setRestrictedMode(on)
        if restrictedMode != on { restrictedMode = on }
    }

    /// Reads Liked Music again: on sign-in and whenever Liked Songs opens.
    func loadLiked() async throws {
        let tracks = try await ytm.likedSongs()
        liked = tracks
        likedIDs = Set(tracks.map(\.videoID))
    }

    /// Reads the account's playlists, every page: on sign-in.
    func loadPlaylists() async throws {
        playlists = try await ytm.playlists().filter { $0.browseID != "VLLM" }
    }

    /// Renames one of the account's playlists: the sidebar and its page show the new name at once, and the old one
    /// again if YouTube Music says no.
    @discardableResult
    func renamePlaylist(_ browseID: String, to title: String) async -> Bool {
        let before = playlists
        playlists = playlists.map { card in
            card.browseID != browseID ? card : PlaylistCard(browseID: card.browseID, title: title,
                                                            subtitle: card.subtitle, thumbnails: card.thumbnails,
                                                            isEditable: card.isEditable)
        }
        do {
            try await ytm.editPlaylist(browseID, title: title)
            devLog("renamed \(browseID)")
            return true
        } catch {
            playlists = before
            fail("rename \(browseID)", error)
            return false
        }
    }

    /// A playlist YouTube Music no longer has (deleted elsewhere): out of the sidebar.
    func forgetPlaylist(_ browseID: String) {
        playlists.removeAll { $0.browseID == browseID }
    }

    /// Deletes one of the account's playlists, on YouTube Music too: it leaves the sidebar once YouTube Music says
    /// it's gone.
    func deletePlaylist(_ browseID: String) async -> Bool {
        do {
            try await ytm.deletePlaylist(browseID)
            playlists.removeAll { $0.browseID == browseID }
            devLog("deleted \(browseID)")
            return true
        } catch {
            fail("delete \(browseID)", error)
            return false
        }
    }

    /// Likes or unlikes a song: the button changes at once, and changes back if YouTube says no.
    func setLiked(_ isLiked: Bool, videoID: String) async {
        await rate(videoID, isLiked ? .like : .indifferent)
    }

    /// Likes, unlikes or dislikes a song. Like buttons change at once, and change back if YouTube says no.
    func rate(_ videoID: String, _ rating: Rating) async {
        let before = likedIDs
        if rating == .like { likedIDs.insert(videoID) } else { likedIDs.remove(videoID) }
        do {
            try await ytm.rate(videoID, rating)
            if rating != .like { liked?.removeAll { $0.videoID == videoID } }
        } catch {
            likedIDs = before
            fail("\(rating.rawValue) \(videoID)", error)
        }
    }

    /// Makes a playlist, with songs in it or empty, then reads the playlists again so the sidebar lists it
    /// (first, while YouTube Music doesn't list it yet). Nil, and the alert says why, if YouTube says no.
    func createPlaylist(title: String, description: String, privacy: PlaylistPrivacy,
                        videoIDs: [String] = []) async -> PlaylistCard? {
        do {
            let id = try await ytm.createPlaylist(title: title, description: description, privacy: privacy,
                                                  videoIDs: videoIDs)
            devLog("created playlist \(id) with \(videoIDs.count) songs")
            try? await loadPlaylists()
            if let listed = playlists.first(where: { $0.browseID == "VL" + id }) { return listed }
            let made = PlaylistCard(browseID: "VL" + id, title: title, subtitle: "", thumbnails: [], isEditable: true)
            playlists.insert(made, at: 0)
            return made
        } catch {
            fail("new playlist with \(videoIDs.count) songs", error)
            return nil
        }
    }

    /// A change YouTube didn't make: in the log, and in the account's alert.
    func fail(_ what: String, _ error: any Error) {
        devLog("\(what) failed: \(error.localizedDescription)")
        problem = error.localizedDescription
    }

    /// Whose Recently played shows: a hash of the account's handle (or name), so the database doesn't hold
    /// it; "" signed out; nil until that's known (at launch, or signed in but the account not loaded).
    var recentlyPlayedScope: String? {
        guard isSignedIn else { return hasRestored ? "" : nil }
        guard let info else { return nil }
        return SHA256.hash(data: Data((info.handle ?? info.name).utf8)).prefix(8)
            .map { String(format: "%02x", $0) }.joined()
    }

    func signOut() async {
        Self.save(nil)
        session = nil
        info = nil
        liked = nil
        likedIDs = []
        playlists = []
        saver.forget()
        isSignedIn = false
        await ytm.setAuth(nil)
    }
}

/// The toolbar's account button: the account's picture, with Sign Out in its menu; Sign In when signed out.
struct AccountButton: View {
    @Environment(Account.self) private var account
    @State private var signingIn = false

    var body: some View {
        @Bindable var account = account
        Group {
            if account.isSignedIn {
                Menu {
                    if let info = account.info {
                        Text(info.name)
                        if info.isPremium == true { Text("YouTube Premium") }
                    }
                    Divider()
                    Button("Sign Out") { Task { await account.signOut() } }
                } label: {
                    Avatar(info: account.info)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .accessibilityLabel("Account")
            } else {
                Button("Sign In", systemImage: "person.crop.circle") { signingIn = true }
                    .help("Sign in with your Google account")
            }
        }
        .sheet(isPresented: $signingIn) {
            SignInView { cookies in Task { await account.signIn(cookies: cookies) } }
        }
        .alert("YouTube account", isPresented: $account.showsProblem, presenting: account.problem) { _ in
            if !account.isSignedIn { Button("Sign In…") { signingIn = true } }
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }
}

/// The account's picture in a circle; its initial on a purple gradient until the picture loads.
struct Avatar: View {
    let info: AccountInfo?

    var body: some View {
        AsyncImage(url: info?.photo?.artwork(size: 144)) { image in   // YouTube sends a small one
            image.resizable().scaledToFill()
        } placeholder: {
            LinearGradient(colors: [Color(red: 0.37, green: 0.36, blue: 0.9),
                                    Color(red: 0.75, green: 0.35, blue: 0.95)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Text(info?.name.first.map(String.init) ?? "")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
        }
        .frame(width: 36, height: 36)
        .clipShape(.circle)
        .contentShape(.circle)
    }
}
