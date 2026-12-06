import SwiftUI
import YTMKit

/// The signed-in YouTube account, if any. The session's cookies live in the Keychain, and every
/// change (Set-Cookie, rotation) is written back, so the saved copy never goes stale.
@MainActor @Observable
final class Account {
    private(set) var info: AccountInfo?
    private(set) var isSignedIn = false
    private(set) var problem: String?

    nonisolated private static let key = "youtube-cookies"
    @ObservationIgnored private var session: YouTubeSession?

    init() {
        if let saved = Keychain.string(for: Self.key) {
            Task { await signIn(cookies: saved) }
        }
    }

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
                    .help(account.problem ?? "Sign in with your Google account")
            }
        }
        .sheet(isPresented: $signingIn) {
            SignInView { cookies in Task { await account.signIn(cookies: cookies) } }
        }
    }
}
