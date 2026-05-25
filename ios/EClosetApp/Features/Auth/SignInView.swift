import AuthenticationServices
import SwiftUI

struct SignInView: View {
    @ObservedObject var sessionStore: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer()

            VStack(alignment: .leading, spacing: 8) {
                Text("ECloset")
                    .font(.largeTitle.bold())
                Text("Family wardrobe inventory and storage access.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                Task {
                    await handle(result)
                }
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 48)

            #if DEBUG
            Button("Local Debug Sign In") {
                Task {
                    await debugSignIn()
                }
            }
            .buttonStyle(.bordered)
            #endif

            if let errorMessage = sessionStore.errorMessage {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: 520)
    }

    private func handle(_ result: Result<ASAuthorization, Error>) async {
        guard case let .success(authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let identityTokenData = credential.identityToken,
              let identityToken = String(data: identityTokenData, encoding: .utf8) else {
            return
        }

        let displayName = credential.fullName
            .map { PersonNameComponentsFormatter().string(from: $0) }
            .flatMap { $0.isEmpty ? nil : $0 }

        await sessionStore.signInWithApple(
            identityToken: identityToken,
            authorizationCode: credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) },
            displayName: displayName,
            email: credential.email
        )
    }

    #if DEBUG
    private func debugSignIn() async {
        await sessionStore.signInWithApple(
            identityToken: "test-apple-sub:local-debug-user",
            authorizationCode: nil,
            displayName: "Local Debug User",
            email: "local-debug@example.test"
        )
    }
    #endif
}

#Preview {
    SignInView(sessionStore: SessionStore(apiClient: .preview, keychain: .inMemory))
}
