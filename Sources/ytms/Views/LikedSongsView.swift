import SwiftUI
import YTMKit

/// Library › Liked Songs: the account's Liked Music playlist.
struct LikedSongsView: View {
    @Environment(Account.self) private var account
    @Environment(Player.self) private var player
    @State private var tracks: [Track]?
    @State private var error: String?

    var body: some View {
        List {
            ForEach(tracks ?? []) { track in
                Button { TrackActions.play(tracks ?? [], from: track, on: player) } label: { TrackRow(track: track) }
                    .buttonStyle(.plain)
                    .modifier(TrackActions(tracks: tracks ?? [], start: track))
            }
        }
        .overlay {
            if !account.isSignedIn {
                ContentUnavailableView("Sign in to see your liked songs", systemImage: "hand.thumbsup",
                                       description: Text("Use the account button in the toolbar."))
            } else if let error {
                ContentUnavailableView("Couldn't load Liked Songs", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if tracks == nil {
                ProgressView()
            } else if tracks?.isEmpty == true {
                ContentUnavailableView("No liked songs yet", systemImage: "hand.thumbsup")
            }
        }
        .navigationTitle("Liked Songs")
        .navigationSubtitle(tracks.map { "\($0.count) songs" } ?? "")
        .toolbar {
            if let tracks, !tracks.isEmpty {
                Button("Play", systemImage: "play.fill") { player.play(tracks.map(QueueItem.init)) }
            }
        }
        .task(id: account.isSignedIn) {
            tracks = nil
            error = nil
            guard account.isSignedIn else { return }
            do { tracks = try await ytm.likedSongs() } catch { self.error = error.localizedDescription }
        }
    }
}
