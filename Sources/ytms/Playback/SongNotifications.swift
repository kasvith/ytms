import AppKit
import UniformTypeIdentifiers
import UserNotifications

/// Settings › General › Notify when the song changes: a notification for each new song while ytms
/// is in the background. One identifier, so each replaces the last instead of piling up.
@MainActor
enum SongNotifications {
    static let key = "notifySongChanges"
    private static let id = "now-playing"

    /// Unbundled (`swift run`) there's no notification center: `UNUserNotificationCenter.current()`
    /// throws an Objective-C exception and the app dies.
    private static var available: Bool { Bundle.main.bundleIdentifier != nil }

    /// Watches the player for as long as the app runs, from outside it: only `current` matters here.
    static func watch(_ player: Player) {
        guard available else { return }
        Task {
            var last: UUID?
            for await song in Observations({ player.current }) {
                guard let song, song.id != last else { continue }
                last = song.id
                guard UserDefaults.standard.bool(forKey: key), !NSApp.isActive else { continue }
                await post(song)
            }
        }
    }

    /// Asks macOS the first time; after that it answers from System Settings without asking.
    /// Nil when ytms may notify, else why not.
    static func requestPermission() async -> String? {
        guard available else { return "Notifications need ytms.app; this build runs without one." }
        do {
            let allowed = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
            return allowed ? nil : "ytms isn't allowed to notify. Turn it on in System Settings › Notifications."
        } catch {
            return error.localizedDescription
        }
    }

    /// "Artist · Album", the album when it's known.
    static func subtitle(_ song: QueueItem) -> String {
        [song.artist, song.album ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The song, with its cover attached. No sound: the song itself is playing.
    private static func post(_ song: QueueItem) async {
        let content = UNMutableNotificationContent()
        content.title = song.title
        content.body = subtitle(song)
        let cover = await download(song.artworkURL?.artwork(size: 240))
        if let cover, let attachment = try? UNNotificationAttachment(identifier: "cover", url: cover) {
            content.attachments = [attachment]
        }
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
        // Taking it in moves the file into the notification store; this is for when it didn't.
        if let cover { try? FileManager.default.removeItem(at: cover) }
    }

    /// The cover in a temporary file, named for its type so the attachment knows what it is.
    private static func download(_ url: URL?) async -> URL? {
        guard let url, let (data, response) = try? await URLSession.shared.data(from: url) else { return nil }
        let type = response.mimeType.flatMap { UTType(mimeType: $0) } ?? .jpeg
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
            .appendingPathExtension(type.preferredFilenameExtension ?? "jpg")
        do {
            try data.write(to: file)
            return file
        } catch {
            return nil
        }
    }
}
