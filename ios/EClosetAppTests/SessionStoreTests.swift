import XCTest
@testable import EClosetApp

@MainActor
final class SessionStoreTests: XCTestCase {
    override func tearDown() {
        URLProtocolStub.requestHandler = nil
        super.tearDown()
    }

    func testRestoreRefreshesSessionAndLoadsCachedBootstrap() async throws {
        let userDefaults = try makeUserDefaults()
        let cacheStore = HouseholdCacheStore(userDefaults: userDefaults)
        cacheStore.save(.phaseTwoCacheFixture)
        let keychain = InMemoryKeychain(initialToken: "old-refresh")
        let apiClient = makeAPIClient { request in
            XCTAssertEqual(request.url?.path, "/v1/auth/refresh")
            XCTAssertEqual(request.httpMethod, "POST")
            return jsonResponse(
                for: request,
                body: """
                {
                  "user": {
                    "id": "user-1",
                    "displayName": "Parent",
                    "email": "parent@example.test",
                    "createdAt": "2026-05-18T00:00:00Z",
                    "updatedAt": "2026-05-18T00:00:00Z"
                  },
                  "accessToken": "access-token",
                  "accessTokenExpiresAt": "2026-05-18T01:00:00Z",
                  "refreshToken": "new-refresh",
                  "refreshTokenExpiresAt": "2026-08-16T00:00:00Z",
                  "needsHouseholdOnboarding": false
                }
                """
            )
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: cacheStore)

        await store.restore()

        XCTAssertEqual(store.route, .householdReady)
        XCTAssertEqual(store.user?.id, "user-1")
        XCTAssertEqual(store.bearerToken(), "access-token")
        XCTAssertEqual(store.bootstrap?.household?.id, "household-cached")
        XCTAssertEqual(keychain.token, "new-refresh")
    }

    func testRestoreExpiresSessionAndClearsRefreshTokenWhenRefreshFails() async throws {
        let keychain = InMemoryKeychain(initialToken: "stale-refresh")
        let apiClient = makeAPIClient { request in
            HTTPURLResponse(
                url: request.url!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ).map { ($0, Data(#"{"message":"Unauthorized"}"#.utf8)) }!
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: HouseholdCacheStore(userDefaults: try makeUserDefaults()))

        await store.restore()

        XCTAssertEqual(store.route, .expired)
        XCTAssertNil(store.bearerToken())
        XCTAssertNil(keychain.token)
    }
}

private final class InMemoryKeychain {
    var token: String?

    init(initialToken: String?) {
        token = initialToken
    }

    var client: KeychainClient {
        KeychainClient(
            readRefreshToken: { self.token },
            saveRefreshToken: { self.token = $0 },
            deleteRefreshToken: { self.token = nil }
        )
    }
}

private func makeAPIClient(
    handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)
) -> APIClient {
    URLProtocolStub.requestHandler = handler
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [URLProtocolStub.self]
    return APIClient(
        baseURL: URL(string: "https://ecloset.test")!,
        session: URLSession(configuration: configuration)
    )
}

private func jsonResponse(for request: URLRequest, body: String) -> (HTTPURLResponse, Data) {
    let response = HTTPURLResponse(
        url: request.url!,
        statusCode: 200,
        httpVersion: nil,
        headerFields: ["Content-Type": "application/json"]
    )!
    return (response, Data(body.utf8))
}

private func makeUserDefaults() throws -> UserDefaults {
    let suiteName = "SessionStoreTests.\(UUID().uuidString)"
    let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    userDefaults.removePersistentDomain(forName: suiteName)
    return userDefaults
}

private final class URLProtocolStub: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private extension HouseholdBootstrap {
    static let phaseTwoCacheFixture = HouseholdBootstrap(
        needsHouseholdOnboarding: false,
        currentUser: AuthUser(
            id: "user-1",
            displayName: "Parent",
            email: "parent@example.test",
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        household: Household(id: "household-cached", name: "Cached Home", version: 1, serverVersion: 7),
        membership: HouseholdMembership(id: "membership-1", householdId: "household-cached", userId: "user-1", role: .admin),
        familyMembers: [],
        storageNodes: [],
        recentGarments: [],
        permissions: PermissionSummary(
            canManageHousehold: true,
            canManageInvites: true,
            canManageMembers: true,
            canManageStorage: true,
            canManageGarments: true,
            canManageGarmentState: true
        ),
        serverTime: Date(timeIntervalSince1970: 0),
        serverVersion: 7
    )
}
