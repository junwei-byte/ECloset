import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var route: SessionRoute = .checking
    @Published private(set) var user: AuthUser?
    @Published private(set) var bootstrap: HouseholdBootstrap?
    @Published private(set) var errorMessage: String?

    private let apiClient: APIClient
    private let keychain: KeychainClient
    private let cacheStore: HouseholdCacheStore
    private var accessToken: String?

    init(apiClient: APIClient, keychain: KeychainClient = .live, cacheStore: HouseholdCacheStore = HouseholdCacheStore()) {
        self.apiClient = apiClient
        self.keychain = keychain
        self.cacheStore = cacheStore
    }

    func restore() async {
        guard let refreshToken = keychain.readRefreshToken() else {
            route = .signedOut
            return
        }

        do {
            let session = try await apiClient.refreshSession(refreshToken: refreshToken)
            apply(session)
            bootstrap = cacheStore.load()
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
            errorMessage = signInErrorMessage(for: error)
        }
    }

    func signOut() async {
        if let token = keychain.readRefreshToken(), let accessToken {
            try? await apiClient.signOut(refreshToken: token, accessToken: accessToken)
        }
        try? keychain.deleteRefreshToken()
        accessToken = nil
        user = nil
        bootstrap = nil
        cacheStore.clear()
        route = .signedOut
    }

    func bearerToken() -> String? {
        accessToken
    }

    func markHouseholdReady() {
        route = .householdReady
    }

    func updateBootstrap(_ bootstrap: HouseholdBootstrap) {
        self.bootstrap = bootstrap
        cacheStore.save(bootstrap)
        route = bootstrap.needsHouseholdOnboarding ? .needsHouseholdOnboarding : .householdReady
    }

    private func apply(_ session: AuthSessionResponse) {
        user = session.user
        accessToken = session.accessToken
        try? keychain.saveRefreshToken(session.refreshToken)
        route = session.needsHouseholdOnboarding ? .needsHouseholdOnboarding : .householdReady
    }

    private func signInErrorMessage(for error: Error) -> String {
        #if DEBUG
        return "Debug sign in failed: \(error.localizedDescription)"
        #else
        return "Session expired. Sign in again to continue."
        #endif
    }
}
