import SwiftUI

/// Settings › Account's first row: who's signed in, whether it's Premium, and Sign Out, which asks first.
struct SignedInRow: View {
    @Environment(Account.self) private var account
    @State private var confirmingSignOut = false

    var body: some View {
        HStack(spacing: 12) {
            Avatar(info: account.info)
                .accessibilityHidden(true)   // the name beside it says who
            VStack(alignment: .leading, spacing: 2) {
                Text(account.info?.name ?? "Your account")
                Text("Signed in with Google")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if account.info?.isPremium == true {
                Text("Premium")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.tint, in: .capsule)
            }
            Button("Sign Out…", action: confirmSignOut)
                .confirmationDialog("Sign out of YouTube Music?", isPresented: $confirmingSignOut) {
                    Button("Sign Out", role: .destructive, action: signOut)
                } message: {
                    Text("ytms forgets your session on this Mac. Your downloads stay.")
                }
        }
    }

    private func confirmSignOut() {
        confirmingSignOut = true
    }

    private func signOut() {
        Task { await account.signOut() }
    }
}
