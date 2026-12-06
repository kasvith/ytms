import SwiftUI
import WebKit

/// Google sign-in, in a web view inside ytms. Once the page lands on music.youtube.com signed in,
/// it hands back that site's cookies as one `Cookie` header.
struct SignInView: View {
    let onSignedIn: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            SignInWebView { header in
                onSignedIn(header)
                dismiss()
            }
            Divider()
            HStack {
                Text("ytms keeps your session in your Keychain, on this Mac only.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(12)
        }
        .frame(width: 480, height: 700)
    }
}

/// The web view's cookie store is non-persistent: ytms keeps the only copy of the session, so
/// cookie rotation never leaves a stale twin behind for Google to flag as stolen.
private struct SignInWebView: NSViewRepresentable {
    static let start = URL(string:
        "https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fmusic.youtube.com%2F")!
    /// WKWebView's own user agent has no "Version/… Safari/…", so Google and YouTube Music treat it
    /// as an unknown browser. Say it's Safari, which is the engine it is.
    static let userAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) "
        + "Version/26.0 Safari/605.1.15"

    let onSignedIn: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onSignedIn: onSignedIn) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: config)
        view.customUserAgent = Self.userAgent
        view.navigationDelegate = context.coordinator
        view.load(URLRequest(url: Self.start))
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        private let onSignedIn: (String) -> Void
        private var done = false

        init(onSignedIn: @escaping (String) -> Void) { self.onSignedIn = onSignedIn }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard !done, webView.url?.host == "music.youtube.com" else { return }
            Task {
                let all = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
                let cookies = all.filter { Self.applies($0.domain, to: "music.youtube.com") }
                // Landing there signed out also gets here; only a signed-in session has SAPISID.
                guard !done, cookies.contains(where: { $0.name == "SAPISID" }) else { return }
                done = true
                onSignedIn(cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; "))
            }
        }

        /// Whether a cookie set for `domain` (".youtube.com", "music.youtube.com") is sent to `host`.
        static func applies(_ domain: String, to host: String) -> Bool {
            let domain = domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased()
            return !domain.isEmpty && (host == domain || host.hasSuffix("." + domain))
        }
    }
}
