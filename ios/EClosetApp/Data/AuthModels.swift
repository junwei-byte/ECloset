import Foundation

struct AuthUser: Decodable, Equatable, Identifiable {
    let id: String
    let displayName: String?
    let email: String?
    let createdAt: Date?
    let updatedAt: Date?
}

struct AuthSessionResponse: Decodable, Equatable {
    let user: AuthUser
    let accessToken: String
    let accessTokenExpiresAt: Date
    let refreshToken: String
    let refreshTokenExpiresAt: Date
    let needsHouseholdOnboarding: Bool
}

struct AppleSignInRequest: Encodable {
    let identityToken: String
    let authorizationCode: String?
    let displayName: String?
    let email: String?
    let deviceLabel: String?
}

struct RefreshSessionRequest: Encodable {
    let refreshToken: String
    let deviceLabel: String?
}

struct SignOutRequest: Encodable {
    let refreshToken: String
}

enum SessionRoute: Equatable {
    case checking
    case signedOut
    case needsHouseholdOnboarding
    case householdReady
    case expired
}
