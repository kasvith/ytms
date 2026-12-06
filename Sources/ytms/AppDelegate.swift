import AppKit
import SwiftUI
import UserNotifications

/// The Dock menu, as in the design: Play or Pause, Next, Previous; Like, Start Radio, Crossfade.
/// macOS adds the windows, Options, Hide and Quit after it. Also where notification clicks land.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var player: Player?
    var account: Account?
    var updates: UpdateChecker?
    var openWindow: OpenWindowAction?

    /// Before launch finishes, so a click on an update notification that launched ytms still arrives.
    /// Unbundled (`swift run`) there's no notification center to be the delegate of.
    func applicationWillFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleIdentifier != nil { UNUserNotificationCenter.current().delegate = self }
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        guard let player else { return nil }
        let menu = NSMenu()
        menu.autoenablesItems = false
        let song = player.current
        menu.addItem(ActionMenuItem(player.isPlaying ? "Pause" : "Play", enabled: song != nil,
                                    handler: player.togglePlay))
        menu.addItem(ActionMenuItem("Next", enabled: player.upNext != nil, handler: player.next))
        menu.addItem(ActionMenuItem("Previous", enabled: song != nil, handler: player.previous))
        menu.addItem(.separator())
        if let account, account.isSignedIn, let song {
            let liked = account.likedIDs.contains(song.videoID)
            menu.addItem(ActionMenuItem("Like", checked: liked) {
                Task { await account.setLiked(!liked, videoID: song.videoID) }
            })
        }
        menu.addItem(ActionMenuItem("Start Radio", enabled: song != nil) {
            guard let song else { return }
            Task { await player.playRadio(from: song) }
        })
        let crossfade = player.settings
        menu.addItem(ActionMenuItem("Crossfade · \(Int(crossfade.length)) s", checked: crossfade.enabled) {
            player.settings.enabled.toggle()
        })
        return menu
    }
}

/// Update notifications show even while ytms is in front (it's news either way), and a click opens the
/// update window. A song's notification stays hidden then, as it was before ytms had a delegate, and
/// a click on one just brings ytms forward.
extension AppDelegate: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        UpdateNotifications.isUpdate(notification.request.identifier) ? [.banner, .list] : []
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard UpdateNotifications.isUpdate(response.notification.request.identifier) else { return }
        await showUpdate()
    }

    /// A notification from an earlier run may arrive before this run has checked: check first.
    private func showUpdate() async {
        guard let updates, let openWindow else { return }
        if updates.available == nil { await updates.check(userAsked: true) }
        if updates.available != nil { UpdateWindow.show(openWindow) }
    }
}
