import SwiftUI
import YTMKit

/// The signed-in YouTube account, if any. The session's cookies live in the Keychain, and every
/// change (Set-Cookie, rotation) is written back, so the saved copy never goes stale.
@MainActor @Observable
final class Account {
    private(set) var info: AccountInfo?
    private(set) var isSignedIn = false
    var problem: String?

    /// For `.alert(isPresented:)`: dismissing the alert clears the problem.
    var showsProblem: Bool {
        get { problem != nil }
        set { if !newValue { problem = nil } }
    }

    nonisolated private static let key = "youtube-cookies"
    @ObservationIgnored private var session: YouTubeSession?

    @ObservationIgnored private var restored = false

    /// Signs back in with the saved session. Off the main thread: a Keychain read can wait on
    /// macOS's "allow access" dialog (every rebuild while ad-hoc signed), and the UI mustn't.
    func restore() async {
        guard !restored else { return }
        restored = true
        if let saved = await Self.savedCookies() { await signIn(cookies: saved) }
    }

    @concurrent nonisolated private static func savedCookies() async -> String? { Keychain.string(for: key) }

    func signIn(cookies: String) async {
        problem = nil
        Keychain.set(cookies, for: Self.key)
        let session = YouTubeSession(cookies: cookies) { Keychain.set($0, for: Account.key) }
        self.session = session
        await ytm.setAuth(session)
        await session.startRotating()
        isSignedIn = true
        do {
            info = try await ytm.account()
        } catch YTMError.signedOut {
            await signOut()
            problem = "Your YouTube session ended. Sign in again."
        } catch {
            problem = error.localizedDescription
        }
    }

    func signOut() async {
        Keychain.set(nil, for: Self.key)
        session = nil
        info = nil
        isSignedIn = false
        await ytm.setAuth(nil)
    }
}

/// The toolbar's account button: Sign In…, or the account with Sign Out.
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
                    Label(account.info?.name ?? "Account", systemImage: "person.crop.circle.fill")
                }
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
