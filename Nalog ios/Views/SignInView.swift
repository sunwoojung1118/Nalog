import SwiftUI

struct SignInView: View {
    @EnvironmentObject var authVM: AuthViewModel

    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var isSignUp = false
    @State private var isLoading = false
    @FocusState private var focused: Field?

    private enum Field { case name, email, password }

    var body: some View {
        ZStack {
            backgroundGradient

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 32) {
                    header
                    fields
                    actionButton
                    toggleMode
                }
                .padding(28)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.4), .white.opacity(0.1)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ), lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.12), radius: 30, x: 0, y: 10)
                .padding(.horizontal, 24)

                Spacer()
                Spacer()
            }
        }
        .onAppear {
            if authVM.pendingSignUpMode {
                isSignUp = true
                authVM.pendingSignUpMode = false
            }
        }
        .alert("Error", isPresented: .constant(authVM.error != nil)) {
            Button("OK") { authVM.error = nil }
        } message: {
            Text(authVM.error ?? "")
        }
    }

    private var backgroundGradient: some View {
        ZStack {
            Color(red: 0.98, green: 0.95, blue: 0.93).ignoresSafeArea()
            Circle()
                .fill(Color.nalog.opacity(0.18))
                .frame(width: 340, height: 340)
                .blur(radius: 80)
                .offset(x: 100, y: -200)
            Circle()
                .fill(Color.nalogDark.opacity(0.12))
                .frame(width: 260, height: 260)
                .blur(radius: 60)
                .offset(x: -120, y: 100)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("nalog")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(Color.nalog)

            Text(isSignUp ? "Create your account" : "Welcome back")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
        }
    }

    private var fields: some View {
        VStack(spacing: 12) {
            if isSignUp {
                inputField(icon: "person", placeholder: "Your name", text: $displayName,
                           isSecure: false, field: .name)
                    .transition(.asymmetric(
                        insertion: .push(from: .top).combined(with: .opacity),
                        removal: .push(from: .bottom).combined(with: .opacity)
                    ))
            }
            inputField(icon: "envelope", placeholder: "Email", text: $email,
                       isSecure: false, field: .email)
            inputField(icon: "lock", placeholder: "Password", text: $password,
                       isSecure: true, field: .password)
        }
        .animation(.spring(response: 0.35), value: isSignUp)
    }

    private func inputField(icon: String, placeholder: String,
                            text: Binding<String>, isSecure: Bool, field: Field) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(Color.nalog.opacity(0.7))
                .frame(width: 20)

            if isSecure {
                SecureField(placeholder, text: text)
                    .font(.system(size: 15))
                    .focused($focused, equals: field)
                    .submitLabel(.go)
                    .onSubmit { Task { await submit() } }
            } else {
                TextField(placeholder, text: text)
                    .font(.system(size: 15))
                    .focused($focused, equals: field)
                    .keyboardType(field == .email ? .emailAddress : .default)
                    .autocorrectionDisabled()
                    .autocapitalization(field == .name ? .words : .none)
                    .submitLabel(.next)
                    .onSubmit {
                        switch field {
                        case .name:  focused = .email
                        case .email: focused = .password
                        case .password: break
                        }
                    }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.secondary.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(focused == field ? Color.nalog.opacity(0.4) : Color.clear, lineWidth: 1.5)
        )
        .animation(.easeInOut(duration: 0.15), value: focused)
    }

    private var isFormValid: Bool {
        !email.isEmpty && !password.isEmpty && (!isSignUp || !displayName.isEmpty)
    }

    private var actionButton: some View {
        Button {
            Task { await submit() }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(isSignUp ? "Create Account" : "Sign In")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Color.nalog, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLoading || !isFormValid)
        .opacity(isFormValid ? 1 : 0.5)
        .animation(.easeInOut(duration: 0.15), value: isFormValid)
    }

    private var toggleMode: some View {
        Button {
            withAnimation(.spring(response: 0.3)) {
                isSignUp.toggle()
                authVM.error = nil
                displayName = ""
            }
        } label: {
            HStack(spacing: 4) {
                Text(isSignUp ? "Already have an account?" : "Don't have an account?")
                    .foregroundStyle(.secondary)
                Text(isSignUp ? "Sign In" : "Sign Up")
                    .foregroundStyle(Color.nalog)
            }
            .font(.system(size: 14))
        }
        .buttonStyle(.plain)
    }

    private func submit() async {
        focused = nil
        isLoading = true
        defer { isLoading = false }
        if isSignUp {
            await authVM.signUp(email: email, password: password)
            // If signup succeeded, set the display name on the auto-created profile
            if authVM.error == nil, let userId = authVM.session?.user.id {
                let name = displayName.trimmingCharacters(in: .whitespaces)
                let handle = name.lowercased()
                    .components(separatedBy: .whitespaces).joined()
                    .filter { $0.isLetter || $0.isNumber }
                try? await ProfileService.upsertProfile(
                    userId: userId, displayName: name,
                    handle: handle, bio: nil, aspires: []
                )
            }
        } else {
            await authVM.signIn(email: email, password: password)
        }
    }
}

#Preview {
    SignInView()
        .environmentObject(AuthViewModel())
}
