import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var route: SessionRoute = .checking
    @Published private(set) var user: AuthUser?
    @Published private(set) var errorMessage: String?

    private let apiClient: APIClient
    private let keychain: KeychainClient
    private var accessToken: String?

    init(apiClient: APIClient, keychain: KeychainClient = .live) {
        self.apiClient = apiClient
        self.keychain = keychain
    }

    func restore() async {
        guard let refreshToken = keychain.readRefreshToken() else {
            route = .signedOut
            return
        }

        do {
            let session = try await apiClient.refreshSession(refreshToken: refreshToken)
            apply(session)
        } catch {
            try? keychain.deleteRefreshToken()
            accessToken = nil
            route = .expired
        }
    }

    func signInWithApple(identityToken: String, authorizationCode: String?, displayName: String?, email: String?) async {
        errorMessage = nil
        route = .checking

        do {
            let session = try await apiClient.signInWithApple(
                identityToken: identityToken,
                authorizationCode: authorizationCode,
                displayName: displayName,
                email: email
            )
            apply(session)
        } catch {
            route = .signedOut
            errorMessage = "Session expired. Sign in again to continue."
        }
    }

    func signOut() async {
        if let token = keychain.readRefreshToken(), let accessToken {
            try? await apiClient.signOut(refreshToken: token, accessToken: accessToken)
        }
        try? keychain.deleteRefreshToken()
        accessToken = nil
        user = nil
        route = .signedOut
    }

    func bearerToken() -> String? {
        accessToken
    }

    func markHouseholdReady() {
        route = .householdReady
    }

    private func apply(_ session: AuthSessionResponse) {
        user = session.user
        accessToken = session.accessToken
        try? keychain.saveRefreshToken(session.refreshToken)
        route = session.needsHouseholdOnboarding ? .needsHouseholdOnboarding : .householdReady
    }
}
