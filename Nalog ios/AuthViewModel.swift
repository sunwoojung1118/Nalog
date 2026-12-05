import SwiftUI
import Supabase

@MainActor
class AuthViewModel: ObservableObject {
    @Published var session: Session?
    @Published var isLoading = true
    @Published var error: String?
    @Published var pendingSignUpMode = false

    init() {
        Task { await listenToAuth() }
    }

    private func listenToAuth() async {
        for await (_, session) in await supabase.auth.authStateChanges {
            self.session = session
            self.isLoading = false
        }
    }

    func signIn(email: String, password: String) async {
        error = nil
        do {
            try await supabase.auth.signIn(email: email, password: password)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signUp(email: String, password: String) async {
        error = nil
        do {
            try await supabase.auth.signUp(email: email, password: password)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signOut() async {
        do {
            try await supabase.auth.signOut()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
