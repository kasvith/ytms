import SwiftUI
import YTMKit

/// New Playlist: its title, description and who can see it. From a song's menu the song goes in it; from
/// the sidebar's + it's made empty and opens.
struct NewPlaylistSheet: View {
    var track: Track?
    @Environment(Account.self) private var account
    @Environment(\.page) private var page
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var details = ""
    @State private var privacy = PlaylistPrivacy.private

    var body: some View {
        Form {
            Section("New Playlist") {
                TextField("Title", text: $title, prompt: Text("Required"))
                TextField("Description", text: $details, axis: .vertical)
                    .lineLimit(2...5)
                Picker("Privacy", selection: $privacy) {
                    Text("Private").tag(PlaylistPrivacy.private)
                    Text("Unlisted").tag(PlaylistPrivacy.unlisted)
                    Text("Public").tag(PlaylistPrivacy.public)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", role: .cancel, action: cancel)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Create", action: create)
                    .disabled(trimmedTitle.isEmpty)
            }
        }
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func cancel() { dismiss() }

    /// Closes at once; YouTube's answer comes later (the banner, or the new playlist's page), a failure as
    /// the account's alert.
    private func create() {
        let account = self.account, title = trimmedTitle, details = self.details, privacy = self.privacy
        let page = self.page
        if let track {
            let song = QueueItem(track)
            Task { await account.saver.create(title: title, description: details, privacy: privacy, with: song) }
        } else {
            Task {
                guard let made = await account.createPlaylist(title: title, description: details, privacy: privacy)
                else { return }
                page?.wrappedValue = .collection(made.browseID)
            }
        }
        dismiss()
    }
}
