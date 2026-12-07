import AppKit
import ImageIO
import UniformTypeIdentifiers
import WidgetKit
import WidgetShared

/// The desktop widgets (the ytmsWidgets extension), from the app's side: what they show, and what
/// their buttons do. Whenever the song, play state, like or Up Next changes, a snapshot and its covers
/// go where the extension reads them and the widgets reload: at most once a second, the latest winning.
@MainActor
enum DesktopWidgets {
    /// Covers are saved this many pixels across: the widget's biggest is 138 points.
    static let coverPixels = 300

    /// What the widgets show now, so a change the intents already wrote isn't published twice.
    private static var shown: WidgetSnapshot?

    static func start(player: Player, account: Account) {
        PlayerIntents.handler = { command in
            let before = state(player, account).snapshot
            switch command {
            case .togglePlay: player.togglePlay()
            case .next: player.next()
            case .previous: player.previous()
            case .toggleLike:
                guard account.isSignedIn, let song = player.current else { return }
                let liked = account.likedIDs.contains(song.videoID)
                await account.setLiked(!liked, videoID: song.videoID)
            case .play(let id):
                if let i = player.queue.firstIndex(where: { $0.id.uuidString == id }) { player.start(i) }
            }
            // The widget reloads as this returns: its snapshot has to say what happened by then. A skip
            // lands at its quick fade's midpoint, or once the song before has loaded: wait, a while at most.
            let deadline = ContinuousClock.now + .seconds(1.5)
            while !state(player, account).snapshot.needsReload(from: before), ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(50))
            }
            let (snapshot, _) = state(player, account)
            try? snapshot.write()
            shown = snapshot
        }
        // Unbundled (`swift run`) there are no widgets to feed.
        guard Bundle.main.bundleIdentifier != nil else { return }
        Task {
            // Observations fires on each of the player's 0.1 s ticks; `needsReload` lets only real changes through.
            for await (snapshot, songs) in Observations({ state(player, account) }) {
                guard snapshot.needsReload(from: shown) else { continue }
                shown = snapshot
                await publish(snapshot, songs)
                try? await Task.sleep(for: .seconds(1))   // what changes meanwhile arrives as one
            }
        }
        // Quitting while it plays would leave the widgets' bar running: they show it paused, as the next launch opens.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil,
                                               queue: .main) { _ in
            MainActor.assumeIsolated {
                var snapshot = state(player, account).snapshot
                snapshot.position = snapshot.position(at: .now)
                snapshot.isPlaying = false
                try? snapshot.write()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    /// The player as the widgets show it, and the songs whose covers it needs: the one before too, so
    /// Previous has its cover at once.
    static func state(_ player: Player, _ account: Account,
                      now: Date = .now) -> (snapshot: WidgetSnapshot, songs: [QueueItem]) {
        guard let i = player.index else { return (WidgetSnapshot(date: now), []) }
        let songs = Array(player.queue[i...].prefix(5))
        let entries = songs.map { song in
            WidgetSnapshot.Song(id: song.id.uuidString, title: song.title, artist: song.artist,
                                cover: song.artworkURL == nil ? nil : coverFile(song), duration: song.duration,
                                isLiked: account.isSignedIn ? account.likedIDs.contains(song.videoID) : nil)
        }
        let snapshot = WidgetSnapshot(
            song: entries[0], isPlaying: player.isPlaying, position: player.position, duration: player.duration,
            date: now, isLiked: account.isSignedIn ? account.likedIDs.contains(songs[0].videoID) : nil,
            upNext: Array(entries.dropFirst()))
        return (snapshot, (i > 0 ? [player.queue[i - 1]] : []) + songs)
    }

    private static func coverFile(_ song: QueueItem) -> String { "\(song.videoID).jpg" }

    /// Saves the covers it doesn't have yet, writes the snapshot, lets go of covers nothing shows any
    /// more, and reloads the widgets.
    private static func publish(_ snapshot: WidgetSnapshot, _ songs: [QueueItem]) async {
        let folder = WidgetSnapshot.folder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for song in songs {
                let file = folder.appending(path: coverFile(song))
                guard let url = song.artworkURL?.artwork(size: coverPixels).unboxed,
                      !FileManager.default.fileExists(atPath: file.path) else { continue }
                await saveCover(from: url, to: file)
            }
            try snapshot.write()
            let keep = Set(songs.map(coverFile) + [WidgetSnapshot.fileName])
            for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            where !keep.contains(file.lastPathComponent) {
                try? FileManager.default.removeItem(at: file)
            }
        } catch {
            devLog("widgets: \(error.localizedDescription)")
        }
        WidgetCenter.shared.reloadAllTimelines()
        devLog("widgets: \(snapshot.isPlaying ? "playing" : "paused") \(snapshot.song?.title ?? "nothing")")
    }

    /// The cover as a small JPEG, whatever size and kind of picture it came as (a widget can't load a URL).
    private static func saveCover(from url: URL, to file: URL) async {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceThumbnailMaxPixelSize: coverPixels] as CFDictionary
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options),
              let out = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { return devLog("widgets: no cover from \(url)") }
        CGImageDestinationAddImage(out, image, nil)
        CGImageDestinationFinalize(out)
    }
}
