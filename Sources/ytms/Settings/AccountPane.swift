import SwiftUI

struct AccountPane: View {
    @Environment(Account.self) private var account
    @AppStorage("reportHistory") private var reportsHistory = true
    @AppStorage("restrictedMode") private var restrictedMode = false
    @State private var signingIn = false

    var body: some View {
        Form {
            Section {
                if account.isSignedIn {
                    SignedInRow()
                } else {
                    LabeledContent {
                        Button("Sign In…", action: signIn)
                    } label: {
                        Text("Not signed in")
                        Text("Your library, likes and mixes come with your Google account.")
                    }
                }
            }
            Section("History and content") {
                Toggle(isOn: $reportsHistory) {
                    Text("Add to YouTube history")
                    Text("Keeps Listen again and your recommendations in sync.")
                }
                Toggle(isOn: $restrictedMode) {
                    Text("Restricted Mode")
                    Text("Hides explicit songs everywhere.")
                }
                .task(id: restrictedMode) { await account.setRestrictedMode(restrictedMode) }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $signingIn) { SignInView(onSignedIn: finishSignIn) }
    }

    /// As the toolbar's Sign In does: Google's page in a sheet, then the session it hands back.
    private func signIn() {
        signingIn = true
    }

    private func finishSignIn(cookies: String) {
        Task { await account.signIn(cookies: cookies) }
    }
}
